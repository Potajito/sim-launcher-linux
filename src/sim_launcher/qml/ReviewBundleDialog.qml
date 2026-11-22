import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    title: "Prepare Steam Setup Review Bundle"
    modal: true
    standardButtons: Dialog.Ok | Dialog.Cancel
    width: 600
    height: 480
    anchors.centerIn: parent

    background: Rectangle {
        color: "#181a24"
        border.color: "#2e3346"
        border.width: 1
        radius: 8
    }

    property alias originalOptions: originalField.text
    property alias bundleDir: bundleDirField.text

    function openBundle() {
        originalField.text = ""
        bundleDirField.text = ""
        open()
    }

    contentItem: ColumnLayout {
        spacing: 12

        Text {
            text: "This creates a private, isolated directory containing a byte-for-byte backup of your current Steam launch options, the generated fallback.json, and the new steam-options.txt to review before touching Steam."
            color: "#94a3b8"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Text {
            text: "Current Steam Launch Options:"
            color: "#cbd5e1"
            font.bold: true
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.preferredHeight: 120
            TextArea {
                id: originalField
                placeholderText: "Paste your existing Steam Launch Options here exactly..."
                color: "#f8fafc"
                wrapMode: TextArea.Wrap
                background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Bundle Directory:"; color: "#cbd5e1"; Layout.preferredWidth: 120 }
            TextField {
                id: bundleDirField
                placeholderText: "e.g. ~/.config/sim-launcher/steam-review"
                Layout.fillWidth: true
                color: "#f8fafc"
                background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
            }
            SimButton {
                text: "Browse…"
                variant: "secondary"
                onClicked: {
                    var p = controller.browseDirectory("Select Directory for Review Bundle")
                    if (p) bundleDirField.text = p
                }
            }
        }

        Text {
            text: "Note: The parent directory must be user-owned and private (0700). The target bundle directory must not already exist."
            color: "#64748b"
            font.pixelSize: 11
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }
}
