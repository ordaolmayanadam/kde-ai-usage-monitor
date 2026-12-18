import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // ---- state ---------------------------------------------------------
    property var usage: null        // last parsed helper output
    property string runError: ""
    property bool busy: false
    property int nowTick: 0         // bumped every 30 s so countdowns update

    readonly property var cfg: Plasmoid.configuration
    readonly property string helperPath: decodeURIComponent(
        Qt.resolvedUrl("../code/ai_usage.py").toString().replace(/^file:\/\//, ""))

    readonly property var limits: usage && usage.limits && usage.limits.ok ? usage.limits : null
    readonly property var local: usage && usage.local && usage.local.ok ? usage.local : null
    readonly property real sessionPct: limits && limits.session ? limits.session.percent : -1
    readonly property real weeklyPct: limits && limits.weekly ? limits.weekly.percent : -1
    readonly property real maxPct: {
        let m = Math.max(sessionPct, weeklyPct)
        if (limits && limits.weekly_scoped)
            for (const s of limits.weekly_scoped) m = Math.max(m, s.percent)
        return m
    }
    readonly property bool hasData: limits !== null || local !== null

    // ---- plasmoid wiring -----------------------------------------------
    Plasmoid.icon: "utilities-system-monitor"
    Plasmoid.status: maxPct >= cfg.criticalThreshold ? PlasmaCore.Types.NeedsAttentionStatus
                                                     : PlasmaCore.Types.ActiveStatus
    // In a panel the compact view is used; on the desktop, the full view once there is room.
    switchWidth: Kirigami.Units.gridUnit * 16
    switchHeight: Kirigami.Units.gridUnit * 14
    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}

    toolTipMainText: i18n("AI Usage Monitor")
    toolTipSubText: tooltipText()
    toolTipTextFormat: Text.StyledText

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Refresh Now")
            icon.name: "view-refresh"
            onTriggered: root.refresh(true)
        }
    ]

    // ---- running the helper --------------------------------------------
    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: function (source, data) {
            disconnectSource(source)
            root.busy = false
            const out = (data["stdout"] || "").trim()
            if (data["exit code"] !== 0 || out === "") {
                const err = (data["stderr"] || "").trim().split("\n").pop()
                root.runError = err || i18n("Helper exited with code %1", data["exit code"])
                return
            }
            try {
                root.usage = JSON.parse(out)
                root.runError = ""
            } catch (e) {
                root.runError = i18n("Could not read helper output: %1", String(e))
            }
        }
    }

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    function refresh(force) {
        if (busy)
            return
        let cmd = shellQuote(cfg.pythonCommand || "python3") + " -I " + shellQuote(helperPath)
                + " --api-interval " + Math.max(60, cfg.apiIntervalSeconds)
        if (force) cmd += " --force"
        if (!cfg.enableLimits) cmd += " --no-limits"
        if (!cfg.enableLocal) cmd += " --no-local"
        busy = true
        executable.connectSource(cmd)
    }

    Timer {
        interval: Math.max(15, root.cfg.refreshSeconds) * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh(false)
    }

    Timer {
        // A hung helper must not block refreshes forever.
        interval: 60000
        running: root.busy
        onTriggered: { root.busy = false; root.runError = i18n("Helper timed out") }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.nowTick++
    }

    Connections {
        target: Plasmoid.configuration
        function onValueChanged(key, value) {
            if (key === "enableLimits" || key === "enableLocal" || key === "pythonCommand")
                root.refresh(false)
        }
    }

    // ---- formatting helpers (used by both representations) -------------
    function severityColor(pct, normal) {
        if (pct >= cfg.criticalThreshold) return Kirigami.Theme.negativeTextColor
        if (pct >= cfg.warningThreshold) return Kirigami.Theme.neutralTextColor
        return normal !== undefined ? normal : Kirigami.Theme.positiveTextColor
    }

    // "claude-opus-5-5" -> "Opus 5.5"
    function modelName(id) {
        const m = /^claude-([a-z]+)-(\d+)(?:-(\d))?(?:-\d{8})?$/.exec(id)
        if (!m) return id
        return m[1].charAt(0).toUpperCase() + m[1].slice(1) + " " + m[2] + (m[3] ? "." + m[3] : "")
    }

    function fmtPct(p) {
        return p < 0 ? "–" : Math.round(p) + "%"
    }

    function fmtTokens(n) {
        if (n === undefined || n === null) return "–"
        if (n >= 1e9) return (n / 1e9).toFixed(n >= 1e10 ? 0 : 1) + "B"
        if (n >= 1e6) return (n / 1e6).toFixed(n >= 1e7 ? 0 : 1) + "M"
        if (n >= 1e3) return (n / 1e3).toFixed(n >= 1e4 ? 0 : 1) + "k"
        return String(n)
    }

    function fmtCost(c) {
        if (c === undefined || c === null) return "–"
        return "$" + (c >= 100 ? c.toFixed(0) : c.toFixed(2))
    }

    // Time left until an ISO timestamp, e.g. "2h 11m" or "3d 4h".
    function fmtUntil(iso) {
        void nowTick
        if (!iso) return ""
        const ms = new Date(iso).getTime() - Date.now()
        if (isNaN(ms)) return ""
        if (ms <= 0) return i18n("now")
        const mins = Math.floor(ms / 60000)
        const d = Math.floor(mins / 1440), h = Math.floor((mins % 1440) / 60), m = mins % 60
        if (d > 0) return d + "d " + h + "h"
        if (h > 0) return h + "h " + m + "m"
        return m + "m"
    }

    function fmtClock(iso, withDay) {
        if (!iso) return ""
        const d = new Date(iso)
        if (isNaN(d.getTime())) return ""
        return Qt.formatDateTime(d, withDay ? "ddd HH:mm" : "HH:mm")
    }

    function fmtAge(seconds) {
        void nowTick
        if (seconds === null || seconds === undefined) return ""
        if (seconds < 90) return i18n("just now")
        if (seconds < 5400) return i18n("%1 min ago", Math.round(seconds / 60))
        return i18n("%1 h ago", Math.round(seconds / 3600))
    }

    function valueColor(pct) {
        return cfg.colorText && pct >= cfg.warningThreshold ? severityColor(pct) : Kirigami.Theme.textColor
    }

    // The values shown in the panel. Each part: {kind, label, value, pct, icon};
    // pct < 0 means the value is not a limit (cost, tokens).
    function panelParts() {
        const parts = []
        if (cfg.enableLimits) {
            if (cfg.showSession) {
                let v = fmtPct(sessionPct)
                if (cfg.showSessionReset && limits && limits.session)
                    v += " ↻" + fmtUntil(limits.session.resets_at)
                parts.push({ kind: "session", label: "5h", value: v, pct: sessionPct, icon: cfg.sessionIcon })
            }
            if (cfg.showWeekly) {
                let v = fmtPct(weeklyPct)
                if (cfg.showWeeklyReset && limits && limits.weekly)
                    v += " ↻" + fmtUntil(limits.weekly.resets_at)
                parts.push({ kind: "weekly", label: "7d", value: v, pct: weeklyPct, icon: cfg.weeklyIcon })
            }
            if (cfg.showWeeklyScoped && limits && limits.weekly_scoped) {
                for (const s of limits.weekly_scoped)
                    parts.push({ kind: "scoped", label: s.name, value: fmtPct(s.percent), pct: s.percent,
                                 icon: cfg.weeklyIcon })
            }
        }
        if (cfg.enableLocal && local) {
            if (cfg.showTodayCost)
                parts.push({ kind: "cost", label: "", value: fmtCost(local.today.cost), pct: -1, icon: "" })
            if (cfg.showTodayTokens)
                parts.push({ kind: "tokens", label: "", value: fmtTokens(local.today.total), pct: -1, icon: "" })
        }
        return parts
    }

    function tooltipText() {
        void nowTick
        const lines = []
        if (limits) {
            if (limits.session)
                lines.push(i18n("5-hour: <b>%1</b>, resets in %2 (%3)", fmtPct(sessionPct),
                                fmtUntil(limits.session.resets_at), fmtClock(limits.session.resets_at, false)))
            if (limits.weekly)
                lines.push(i18n("Weekly: <b>%1</b>, resets in %2 (%3)", fmtPct(weeklyPct),
                                fmtUntil(limits.weekly.resets_at), fmtClock(limits.weekly.resets_at, true)))
            for (const s of (limits.weekly_scoped || []))
                lines.push(i18n("Weekly %1: <b>%2</b>", s.name, fmtPct(s.percent)))
        }
        if (local)
            lines.push(i18n("Claude Code today: %1 tokens, %2", fmtTokens(local.today.total), fmtCost(local.today.cost)))
        const err = runError || (usage && usage.limits && usage.limits.error) || ""
        if (err) lines.push("<i>" + err + "</i>")
        if (lines.length === 0) lines.push(busy ? i18n("Loading…") : i18n("No data yet"))
        return lines.join("<br>")
    }
}
