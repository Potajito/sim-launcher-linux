import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    title: "Apply iRacing Template"
    modal: true
    standardButtons: Dialog.Ok | Dialog.Cancel
    width: 540
    height: 340
    anchors.centerIn: parent

    background: Rectangle {
        color: "#181a24"
        border.color: "#2e3346"
        border.width: 1
        radius: 8
    }

    property alias hostsPath: hostsField.text
    property alias wrapperPath: wrapperField.text
    property alias profileName: nameField.text

    function openTemplate() {
        nameField.text = "iRacing"
        hostsField.text = ""
        wrapperField.text = ""
        open()
    }

    contentItem: ColumnLayout {
        spacing: 12

        Text {
            text: "This template configures the reference iRacing environment (RADV_PERFMODE=high, DXVK_ASYNC=1, PROTON_LOG=1, WINEDEBUG=+timestamp,fixme-all, LD_PRELOAD=\"\") with nested bwrap hosts binding and irFFB wrapper."
            color: "#94a3b8"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Profile Name:"; color: "#cbd5e1"; Layout.preferredWidth: 100 }
            TextField {
                id: nameField
                text: "iRacing"
                Layout.fillWidth: true
                color: "#f8fafc"
                background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Hosts File:"; color: "#cbd5e1"; Layout.preferredWidth: 100 }
            TextField {
                id: hostsField
                placeholderText: "e.g. ~/.config/lapzero/hosts"
                Layout.fillWidth: true
                color: "#f8fafc"
                background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
            }
            SimButton {
                text: "Browse…"
                variant: "secondary"
                onClicked: {
                    var p = controller.browseFile("Select Hosts File", "")
                    if (p) hostsField.text = p
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { text: "irFFB Wrapper:"; color: "#cbd5e1"; Layout.preferredWidth: 100 }
            TextField {
                id: wrapperField
                placeholderText: "e.g. ~/.local/bin/irffb-proton"
                Layout.fillWidth: true
                color: "#f8fafc"
                background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
            }
            SimButton {
                text: "Browse…"
                variant: "secondary"
                onClicked: {
                    var p = controller.browseFile("Select irFFB Proton Wrapper", "")
                    if (p) wrapperField.text = p
                }
            }
        }
    }
}
