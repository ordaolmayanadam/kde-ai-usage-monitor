import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

MouseArea {
    id: compact

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool showIcon: root.cfg.displayMode !== 2
    readonly property var parts: root.panelParts()
    readonly property bool showText: root.cfg.displayMode !== 1 && parts.length > 0
    // Text-only mode with nothing selected would make the widget vanish.
    readonly property bool iconFallback: !showIcon && !showText
    // Same size the system tray uses (22 px), smaller only if the panel is too thin.
    readonly property int valueIconSize: Kirigami.Units.iconSizes.roundedIconSize(
        Math.min(vertical ? width : height, Kirigami.Units.iconSizes.smallMedium))

    // No horizontal padding: the panel already spaces widgets apart.
    Layout.minimumWidth: vertical ? -1 : grid.implicitWidth
    Layout.preferredWidth: vertical ? -1 : grid.implicitWidth
    Layout.minimumHeight: vertical ? grid.implicitHeight + Kirigami.Units.smallSpacing * 2 : -1
    Layout.preferredHeight: vertical ? grid.implicitHeight + Kirigami.Units.smallSpacing * 2 : -1

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: function (mouse) {
        if (mouse.button === Qt.MiddleButton)
            root.refresh(true)
        else
            root.expanded = !root.expanded
    }

    GridLayout {
        id: grid
        anchors.centerIn: parent
        flow: compact.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        // Gap between values (5h, weekly, ...); the dot separator in text styles sits inside it.
        columnSpacing: Kirigami.Units.largeSpacing
        rowSpacing: compact.vertical ? Kirigami.Units.smallSpacing : 0

        // Same size as the system tray icons next to it.
        readonly property real iconSize: Kirigami.Units.iconSizes.roundedIconSize(
            Math.min(compact.vertical ? compact.width : compact.height, Kirigami.Units.iconSizes.medium) * 0.8)

        UsageGauge {
            visible: compact.showIcon || compact.iconFallback
            Layout.preferredWidth: grid.iconSize
            Layout.preferredHeight: grid.iconSize
            Layout.alignment: Qt.AlignCenter
            outerValue: root.cfg.enableLimits ? root.sessionPct : -1
            innerValue: root.cfg.enableLimits ? root.weeklyPct : -1
            outerColor: root.severityColor(root.sessionPct, Kirigami.Theme.textColor)
            innerColor: root.severityColor(root.weeklyPct, Kirigami.Theme.textColor)
            opacity: root.hasData ? 1 : 0.5

            Kirigami.Icon {
                // Small badge when something is wrong.
                visible: root.runError !== "" || !!(root.usage && root.usage.limits && root.usage.limits.error)
                source: "dialog-warning"
                width: parent.width * 0.45
                height: width
                anchors.right: parent.right
                anchors.bottom: parent.bottom
            }
        }

        Repeater {
            model: compact.showText ? compact.parts : []

            delegate: RowLayout {
                id: part
                required property var modelData
                required property int index

                readonly property int style: root.cfg.labelStyle
                readonly property bool useIcon: style === 1 && modelData.icon !== ""
                readonly property bool useGauge: style === 2 && modelData.pct >= 0
                // Text labels when chosen, or when the chosen icon/gauge doesn't apply to a limit.
                readonly property bool useText: modelData.label !== "" && (style === 0
                    || (modelData.kind === "scoped" && style !== 3)
                    || (style === 1 && modelData.icon === "" && modelData.pct >= 0))

                Layout.alignment: Qt.AlignCenter
                spacing: Kirigami.Units.smallSpacing / 2

                PlasmaComponents.Label {
                    // Dot separator in text styles; icons and gauges separate values already.
                    visible: part.index > 0 && !compact.vertical && (part.style === 0 || part.style === 3)
                    text: "·"
                    opacity: 0.6
                    rightPadding: Kirigami.Units.smallSpacing
                }

                Kirigami.Icon {
                    visible: part.useIcon
                    source: part.modelData.icon
                    Layout.preferredWidth: compact.valueIconSize
                    Layout.preferredHeight: compact.valueIconSize
                    Layout.alignment: Qt.AlignVCenter
                }

                UsageGauge {
                    visible: part.useGauge
                    single: true
                    outerValue: part.modelData.pct
                    outerColor: root.severityColor(part.modelData.pct, Kirigami.Theme.textColor)
                    Layout.preferredWidth: compact.valueIconSize
                    Layout.preferredHeight: compact.valueIconSize
                    Layout.alignment: Qt.AlignVCenter
                }

                PlasmaComponents.Label {
                    text: (part.useText ? part.modelData.label + " " : "") + part.modelData.value
                    color: part.modelData.pct >= 0 ? root.valueColor(part.modelData.pct) : Kirigami.Theme.textColor
                    font: compact.vertical ? Kirigami.Theme.smallFont : Kirigami.Theme.defaultFont
                    wrapMode: Text.NoWrap
                }
            }
        }
    }
}
