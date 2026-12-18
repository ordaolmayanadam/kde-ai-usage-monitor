import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    property alias cfg_enableLimits: enableLimits.checked
    property alias cfg_enableLocal: enableLocal.checked
    property alias cfg_refreshSeconds: refreshSeconds.value
    property alias cfg_apiIntervalSeconds: apiIntervalSeconds.value
    property alias cfg_pythonCommand: pythonCommand.text

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: enableLimits
            Kirigami.FormData.label: i18n("Sources:")
            text: i18n("Claude plan limits (5-hour and weekly)")
        }
        QQC2.Label {
            text: i18n("Read from the same Anthropic endpoint Claude Code's /usage uses, with Claude Code's sign-in. The endpoint is undocumented and may change. The token is never shown, stored or refreshed by this widget.")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.Wrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }
        QQC2.CheckBox {
            id: enableLocal
            text: i18n("Claude Code logs on this computer")
        }
        QQC2.Label {
            text: i18n("Token counts and an API-price cost estimate from ~/.claude/projects. Does not include claude.ai chats or other computers.")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.Wrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.SpinBox {
            id: refreshSeconds
            Kirigami.FormData.label: i18n("Update every:")
            from: 15
            to: 3600
            stepSize: 15
            textFromValue: function (v) { return i18np("%1 second", "%1 seconds", v) }
            valueFromText: function (t) { return parseInt(t) }
        }
        QQC2.SpinBox {
            id: apiIntervalSeconds
            Kirigami.FormData.label: i18n("Check plan limits at most every:")
            from: 60
            to: 3600
            stepSize: 60
            textFromValue: function (v) { return i18np("%1 minute", "%1 minutes", Math.round(v / 60)) }
            valueFromText: function (t) { return parseInt(t) * 60 }
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.TextField {
            id: pythonCommand
            Kirigami.FormData.label: i18n("Python interpreter:")
            placeholderText: "python3"
        }
    }
}
