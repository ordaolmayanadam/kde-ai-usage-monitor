import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.iconthemes as KIconThemes

KCM.SimpleKCM {
    property alias cfg_displayMode: displayMode.currentIndex
    property alias cfg_showSession: showSession.checked
    property alias cfg_showSessionReset: showSessionReset.checked
    property alias cfg_showWeekly: showWeekly.checked
    property alias cfg_showWeeklyReset: showWeeklyReset.checked
    property alias cfg_showWeeklyScoped: showWeeklyScoped.checked
    property alias cfg_showTodayCost: showTodayCost.checked
    property alias cfg_showTodayTokens: showTodayTokens.checked
    property alias cfg_labelStyle: labelStyle.currentIndex
    property string cfg_sessionIcon
    property string cfg_weeklyIcon
    property alias cfg_colorText: colorText.checked
    property alias cfg_warningThreshold: warningThreshold.value
    property alias cfg_criticalThreshold: criticalThreshold.value

    // A button showing the current icon; opens the icon picker, with a reset button.
    component IconChooser: RowLayout {
        id: chooser
        property string iconName
        property string defaultIcon
        signal picked(string name)

        QQC2.Button {
            icon.name: chooser.iconName || chooser.defaultIcon
            icon.width: Kirigami.Units.iconSizes.medium
            icon.height: Kirigami.Units.iconSizes.medium
            onClicked: dialog.open()
            QQC2.ToolTip.text: i18n("Choose icon…")
            QQC2.ToolTip.visible: hovered
        }
        QQC2.ToolButton {
            icon.name: "edit-undo"
            enabled: chooser.iconName !== chooser.defaultIcon
            onClicked: chooser.picked(chooser.defaultIcon)
            QQC2.ToolTip.text: i18n("Use default icon")
            QQC2.ToolTip.visible: hovered
        }
        KIconThemes.IconDialog {
            id: dialog
            onIconNameChanged: if (iconName) chooser.picked(iconName)
        }
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: displayMode
            Kirigami.FormData.label: i18n("Show in panel:")
            model: [i18n("Icon and text"), i18n("Icon only"), i18n("Text only")]
        }

        QQC2.Label {
            text: i18n("The icon's outer ring is the 5-hour limit, the inner ring the weekly limit.")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.Wrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox {
            id: showSession
            Kirigami.FormData.label: i18n("Panel text shows:")
            text: i18n("5-hour limit %")
        }
        QQC2.CheckBox {
            id: showSessionReset
            text: i18n("Time until the 5-hour limit resets")
            enabled: showSession.checked
            leftPadding: Kirigami.Units.gridUnit
        }
        QQC2.CheckBox {
            id: showWeekly
            text: i18n("Weekly limit %")
        }
        QQC2.CheckBox {
            id: showWeeklyReset
            text: i18n("Time until the weekly limit resets")
            enabled: showWeekly.checked
            leftPadding: Kirigami.Units.gridUnit
        }
        QQC2.CheckBox {
            id: showWeeklyScoped
            text: i18n("Per-model weekly limits %")
        }
        QQC2.CheckBox {
            id: showTodayCost
            text: i18n("Claude Code cost today (estimate)")
        }
        QQC2.CheckBox {
            id: showTodayTokens
            text: i18n("Claude Code tokens today")
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.ComboBox {
            id: labelStyle
            Kirigami.FormData.label: i18n("Value labels:")
            model: [i18n("Text (5h 42% · 7d 18%)"), i18n("Icons"), i18n("Mini gauges"), i18n("None (42% · 18%)")]
        }

        IconChooser {
            visible: labelStyle.currentIndex === 1
            Kirigami.FormData.label: i18n("5-hour icon:")
            iconName: cfg_sessionIcon
            defaultIcon: "chronometer"
            onPicked: name => cfg_sessionIcon = name
        }
        IconChooser {
            visible: labelStyle.currentIndex === 1
            Kirigami.FormData.label: i18n("Weekly icon:")
            iconName: cfg_weeklyIcon
            defaultIcon: "view-calendar-week"
            onPicked: name => cfg_weeklyIcon = name
        }

        QQC2.CheckBox {
            id: colorText
            Kirigami.FormData.label: i18n("Style:")
            text: i18n("Color values above the warning level")
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.SpinBox {
            id: warningThreshold
            Kirigami.FormData.label: i18n("Warning at:")
            from: 1
            to: 100
            textFromValue: function (v) { return v + "%" }
            valueFromText: function (t) { return parseInt(t) }
        }
        QQC2.SpinBox {
            id: criticalThreshold
            Kirigami.FormData.label: i18n("Critical at:")
            from: 1
            to: 100
            textFromValue: function (v) { return v + "%" }
            valueFromText: function (t) { return parseInt(t) }
        }
    }
}
