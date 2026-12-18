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
    Layout.preferredHeight: Math.min(content.implicitHeight + header.implicitHeight + Kirigami.Units.largeSpacing * 3,
                                     Kirigami.Units.gridUnit * 40)

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            Kirigami.Heading {
                level: 3
                text: i18n("Claude usage")
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
            }
            PlasmaComponents.Label {
                visible: !!(full.limits && full.limits.plan)
                text: full.limits && full.limits.plan ? full.limits.plan.charAt(0).toUpperCase() + full.limits.plan.slice(1) : ""
                opacity: 0.7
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

    contentItem: PlasmaComponents.ScrollView {
        id: scroll
        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

        ColumnLayout {
            id: content
            width: scroll.availableWidth
            spacing: Kirigami.Units.largeSpacing

            // ---------- errors ----------
            PlasmaComponents.Label {
                visible: root.runError !== ""
                text: root.runError
                color: Kirigami.Theme.negativeTextColor
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            // ---------- plan limits ----------
            ColumnLayout {
                visible: root.cfg.enableLimits
                Layout.fillWidth: true
                spacing: Kirigami.Units.mediumSpacing

                Kirigami.Heading {
                    level: 5
                    text: i18n("Plan limits")
                    opacity: 0.8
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

                PlasmaComponents.Label {
                    readonly property var rows: full.limits ? (full.limits.breakdown || []).filter(r => r.share > 0) : []
                    visible: rows.length > 0
                    text: i18n("This week by app: %1",
                               rows.map(r => r.name + " " + r.share + "%").join(" · "))
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
            }

            Kirigami.Separator {
                visible: root.cfg.enableLimits && root.cfg.enableLocal
                Layout.fillWidth: true
            }

            // ---------- local Claude Code logs ----------
            ColumnLayout {
                visible: root.cfg.enableLocal
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Heading {
                    level: 5
                    text: i18n("Claude Code on this computer")
                    opacity: 0.8
                }
                PlasmaComponents.Label {
                    text: i18n("From local logs. Cost is an API-price estimate, not what your plan bills.")
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                PlasmaComponents.Label {
                    visible: full.localError !== ""
                    text: full.localError
                    color: Kirigami.Theme.neutralTextColor
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                GridLayout {
                    visible: !!full.local
                    columns: 4
                    columnSpacing: Kirigami.Units.largeSpacing
                    rowSpacing: Kirigami.Units.smallSpacing / 2
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.smallSpacing

                    Repeater {
                        model: [i18n("Period"), i18n("Requests"), i18n("Tokens"), i18n("Cost")]
                        PlasmaComponents.Label {
                            required property string modelData
                            required property int index
                            text: modelData
                            font.bold: true
                            opacity: 0.8
                            Layout.fillWidth: index === 0
                            horizontalAlignment: index === 0 ? Text.AlignLeft : Text.AlignRight
                        }
                    }

                    Repeater {
                        model: full.local ? [
                            [i18n("Last 5 hours"), full.local.last_5h],
                            [i18n("Today"), full.local.today],
                            [i18n("Last 7 days"), full.local.last_7d],
                            [i18n("This month"), full.local.month]
                        ].reduce((acc, r) => acc.concat([r[0], String(r[1].requests),
                                                          root.fmtTokens(r[1].total), root.fmtCost(r[1].cost)]), [])
                            : []
                        PlasmaComponents.Label {
                            required property string modelData
                            required property int index
                            text: modelData
                            Layout.fillWidth: index % 4 === 0
                            horizontalAlignment: index % 4 === 0 ? Text.AlignLeft : Text.AlignRight
                        }
                    }
                }

                PlasmaComponents.Label {
                    visible: !!(full.local && full.local.month.models.length > 0)
                    text: i18n("By model, this month")
                    font.bold: true
                    opacity: 0.8
                    Layout.topMargin: Kirigami.Units.smallSpacing
                }

                Repeater {
                    model: full.local ? full.local.month.models : []
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        PlasmaComponents.Label {
                            text: root.modelName(modelData.name)
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        PlasmaComponents.Label {
                            text: root.fmtTokens(modelData.total)
                            opacity: 0.8
                        }
                        PlasmaComponents.Label {
                            text: modelData.priced ? root.fmtCost(modelData.cost) : i18n("no price")
                            Layout.minimumWidth: Kirigami.Units.gridUnit * 3.5
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }

            // ---------- footer ----------
            PlasmaComponents.Label {
                visible: !!(full.limits && full.limits.age_seconds !== null)
                text: full.limits ? i18n("Limits checked %1", root.fmtAge(full.limits.age_seconds)) : ""
                font: Kirigami.Theme.smallFont
                opacity: 0.6
                Layout.topMargin: Kirigami.Units.smallSpacing
            }

            PlasmaComponents.Label {
                visible: !root.hasData && root.runError === ""
                text: root.busy ? i18n("Loading…") : i18n("No data yet")
                opacity: 0.7
            }
        }
    }
}
