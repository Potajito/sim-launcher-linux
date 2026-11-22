import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    title: isEdit ? "Edit Simulator Wrapper" : "Add Simulator Wrapper"
    modal: true
    standardButtons: Dialog.Ok | Dialog.Cancel
    width: 520
    height: 320
    anchors.centerIn: parent

    background: Rectangle {
        color: "#181a24"
        border.color: "#2e3346"
        border.width: 1
        radius: 8
    }

    property bool isEdit: false
    property int editIndex: -1

    property alias executable: exeField.text
    property alias args: argsField.text

    function openForAdd() {
        isEdit = false
        editIndex = -1
        exeField.text = ""
        argsField.text = ""
        open()
    }

    function openForEdit(index, data) {
        isEdit = true
        editIndex = index
        exeField.text = data.executable || ""
        argsField.text = (data.args || []).join(" ")
        open()
    }

    contentItem: ColumnLayout {
        spacing: 12

        Text {
            text: "Wrappers wrap the simulator execution outermost first."
            color: "#94a3b8"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Executable:"; color: "#cbd5e1"; Layout.preferredWidth: 90 }
            TextField {
                id: exeField
                placeholderText: "e.g. bwrap or /path/to/irffb-proton"
                Layout.fillWidth: true
                color: "#f8fafc"
                background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
            }
            SimButton {
                text: "Browse…"
                variant: "secondary"
                onClicked: {
                    var p = controller.browseFile("Select Wrapper Executable", "")
                    if (p) exeField.text = p
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Arguments:"; color: "#cbd5e1"; Layout.preferredWidth: 90 }
            TextField {
                id: argsField
                placeholderText: "Arguments separated by spaces"
                Layout.fillWidth: true
                color: "#f8fafc"
                background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
            }
        }
    }
}
