import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// One plan limit: title, percentage, a bar and the reset time.
ColumnLayout {
    id: row

    property string title
    property real percent: -1
    property string resetsAt: ""
    property bool showDay: false

    spacing: Kirigami.Units.smallSpacing / 2
    Layout.fillWidth: true

    RowLayout {
        Layout.fillWidth: true
        PlasmaComponents.Label {
            text: row.title
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        PlasmaComponents.Label {
            text: root.fmtPct(row.percent)
            font.bold: true
            color: root.severityColor(row.percent, Kirigami.Theme.textColor)
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.round(Kirigami.Units.gridUnit * 0.4)
        radius: height / 2
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.15)

        Rectangle {
            width: parent.width * Math.max(0, Math.min(row.percent, 100)) / 100
            height: parent.height
            radius: parent.radius
            color: root.severityColor(row.percent, Kirigami.Theme.highlightColor)
            Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration } }
        }
    }

    PlasmaComponents.Label {
        visible: row.resetsAt !== ""
        text: i18n("Resets in %1 · %2", root.fmtUntil(row.resetsAt), root.fmtClock(row.resetsAt, row.showDay))
        font: Kirigami.Theme.smallFont
        opacity: 0.7
    }
}
