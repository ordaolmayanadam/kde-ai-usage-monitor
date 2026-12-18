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

    Layout.minimumWidth: vertical ? -1 : grid.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.preferredWidth: vertical ? -1 : grid.implicitWidth + Kirigami.Units.smallSpacing * 2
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
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: 0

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

        PlasmaComponents.Label {
            visible: compact.showText
            Layout.alignment: Qt.AlignCenter
            textFormat: Text.StyledText
            text: compact.parts.join(compact.vertical ? "<br>" : " · ")
            horizontalAlignment: Text.AlignHCenter
            font: compact.vertical ? Kirigami.Theme.smallFont : Kirigami.Theme.defaultFont
            wrapMode: Text.NoWrap
        }
    }
}
