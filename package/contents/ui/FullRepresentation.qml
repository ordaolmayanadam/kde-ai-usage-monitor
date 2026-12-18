import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

PlasmaExtras.Representation {
    id: full

    readonly property var limits: root.limits
    readonly property var local: root.local
    readonly property string limitsError: root.usage && root.usage.limits ? (root.usage.limits.error || "") : ""
    readonly property string localError: root.usage && root.usage.local ? (root.usage.local.error || "") : ""

    Layout.minimumWidth: Kirigami.Units.gridUnit * 20
    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    // Plasma remembers a popup's size, which would keep stale empty space or cut content off
    // after the content changes. Pinning min = max makes the popup always fit its content.
    readonly property real neededHeight: Math.min(content.implicitHeight + header.implicitHeight
                                                  + Kirigami.Units.largeSpacing, Kirigami.Units.gridUnit * 40)
    Layout.minimumHeight: neededHeight
    Layout.preferredHeight: neededHeight
    Layout.maximumHeight: neededHeight

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Heading {
                level: 3
                text: i18n("Claude usage")
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            PlasmaComponents.Label {
                visible: !!(full.limits && full.limits.plan)
                text: full.limits && full.limits.plan ? full.limits.plan.charAt(0).toUpperCase() + full.limits.plan.slice(1) : ""
                opacity: 0.7
                Layout.rightMargin: Kirigami.Units.smallSpacing
            }
            PlasmaComponents.ToolButton {
                icon.name: "view-refresh"
                enabled: !root.busy
                onClicked: root.refresh(true)
                PlasmaComponents.ToolTip { text: i18n("Refresh now") }
            }
            PlasmaComponents.ToolButton {
                icon.name: "configure"
                onClicked: Plasmoid.internalAction("configure").trigger()
                PlasmaComponents.ToolTip { text: i18n("Configure…") }
            }
        }
    }

    // Section title used for both sections.
    component SectionHeading: Kirigami.Heading {
        level: 4
        font.weight: Font.DemiBold
        Layout.fillWidth: true
        Layout.bottomMargin: Kirigami.Units.smallSpacing
    }

    // Small, dimmed explanatory text.
    component Note: PlasmaComponents.Label {
        font: Kirigami.Theme.smallFont
        opacity: 0.7
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }

    // Table cell: first column left-aligned and stretching, numbers right-aligned.
    component Cell: PlasmaComponents.Label {
        property int column: 0
        property bool heading: false
        font.weight: heading ? Font.DemiBold : Font.Normal
        opacity: heading ? 0.75 : 1
        elide: column === 0 ? Text.ElideRight : Text.ElideNone
        horizontalAlignment: column === 0 ? Text.AlignLeft : Text.AlignRight
        Layout.fillWidth: column === 0
        Layout.alignment: (column === 0 ? Qt.AlignLeft : Qt.AlignRight) | Qt.AlignVCenter
    }

    contentItem: PlasmaComponents.ScrollView {
        id: scroll
        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

        ColumnLayout {
            id: content
            width: scroll.availableWidth
            spacing: 0

            // ---------- errors ----------
            PlasmaComponents.Label {
                visible: root.runError !== ""
                text: root.runError
                color: Kirigami.Theme.negativeTextColor
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
            }

            // ---------- plan limits ----------
            ColumnLayout {
                visible: root.cfg.enableLimits
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.largeSpacing

                SectionHeading {
                    text: i18n("Plan limits")
                }

                PlasmaComponents.Label {
                    visible: full.limitsError !== ""
                    text: full.limitsError + (full.limits ? " " + i18n("Showing the last values received.") : "")
                    color: Kirigami.Theme.neutralTextColor
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                LimitRow {
                    visible: !!(full.limits && full.limits.session)
                    title: i18n("5-hour session")
                    percent: root.sessionPct
                    resetsAt: full.limits && full.limits.session ? (full.limits.session.resets_at || "") : ""
                }

                LimitRow {
                    visible: !!(full.limits && full.limits.weekly)
                    title: i18n("Weekly, all models")
                    percent: root.weeklyPct
                    resetsAt: full.limits && full.limits.weekly ? (full.limits.weekly.resets_at || "") : ""
                    showDay: true
                }

                Repeater {
                    model: full.limits ? (full.limits.weekly_scoped || []) : []
                    delegate: LimitRow {
                        required property var modelData
                        title: i18n("Weekly, %1", modelData.name)
                        percent: modelData.percent
                        resetsAt: modelData.resets_at || ""
                        showDay: true
                    }
                }

                Note {
                    readonly property var rows: full.limits ? (full.limits.breakdown || []).filter(r => r.share > 0) : []
                    visible: rows.length > 0
                    text: i18n("This week by app: %1", rows.map(r => r.name + " " + r.share + "%").join(" · "))
                }
            }

            Kirigami.Separator {
                visible: root.cfg.enableLimits && root.cfg.enableLocal
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing * 2
                Layout.bottomMargin: Kirigami.Units.smallSpacing
            }

            // ---------- local Claude Code logs ----------
            ColumnLayout {
                visible: root.cfg.enableLocal
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                SectionHeading {
                    text: i18n("Claude Code on this computer")
                    Layout.bottomMargin: 0
                }
                Note {
                    text: i18n("From local logs. Cost is an API-price estimate, not what your plan bills.")
                }
                PlasmaComponents.Label {
                    visible: full.localError !== ""
                    text: full.localError
                    color: Kirigami.Theme.neutralTextColor
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                // One grid for periods and models so the number columns line up.
                GridLayout {
                    visible: !!full.local
                    columns: 4
                    columnSpacing: Kirigami.Units.largeSpacing * 2
                    rowSpacing: Kirigami.Units.smallSpacing
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.largeSpacing

                    Repeater {
                        model: [i18n("Period"), i18n("Requests"), i18n("Tokens"), i18n("Cost")]
                        Cell {
                            required property string modelData
                            required property int index
                            text: modelData
                            column: index
                            heading: true
                        }
                    }

                    Repeater {
                        model: full.local ? [
                            [i18n("Last 5 hours"), full.local.last_5h],
                            [i18n("Today"), full.local.today],
                            [i18n("Last 7 days"), full.local.last_7d],
                            [i18n("This month"), full.local.month]
                        ].reduce((acc, r) => acc.concat([r[0], r[1].requests.toLocaleString(Qt.locale(), "f", 0),
                                                          root.fmtTokens(r[1].total), root.fmtCost(r[1].cost)]), [])
                            : []
                        Cell {
                            required property string modelData
                            required property int index
                            text: modelData
                            column: index % 4
                        }
                    }

                    Repeater {
                        model: full.local && full.local.month.models.length > 0
                               ? [i18n("Model, this month"), "", "", ""] : []
                        Cell {
                            required property string modelData
                            required property int index
                            text: modelData
                            column: index
                            heading: true
                            Layout.topMargin: Kirigami.Units.largeSpacing
                        }
                    }

                    Repeater {
                        model: full.local ? full.local.month.models.reduce((acc, m) => acc.concat([
                            root.modelName(m.name), m.requests.toLocaleString(Qt.locale(), "f", 0),
                            root.fmtTokens(m.total), m.priced ? root.fmtCost(m.cost) : i18n("no price")]), [])
                            : []
                        Cell {
                            required property string modelData
                            required property int index
                            text: modelData
                            column: index % 4
                        }
                    }
                }
            }

            // ---------- footer ----------
            Note {
                visible: !!(full.limits && full.limits.age_seconds !== null)
                text: full.limits ? i18n("Limits checked %1", root.fmtAge(full.limits.age_seconds)) : ""
                opacity: 0.6
                Layout.topMargin: Kirigami.Units.largeSpacing * 2
            }

            PlasmaComponents.Label {
                visible: !root.hasData && root.runError === ""
                text: root.busy ? i18n("Loading…") : i18n("No data yet")
                opacity: 0.7
                Layout.topMargin: Kirigami.Units.largeSpacing
            }
        }
    }
}
