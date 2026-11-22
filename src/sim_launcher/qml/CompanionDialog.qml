import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    title: isEdit ? "Edit Companion Application" : "Add Companion Application"
    modal: true
    standardButtons: Dialog.Ok | Dialog.Cancel
    width: 600
    height: 600
    anchors.centerIn: parent

    background: Rectangle {
        color: "#181a24"
        border.color: "#2e3346"
        border.width: 1
        radius: 8
    }

    property bool isEdit: false
    property int editIndex: -1
    property string targetList: "before" // "before" or "after"
    property string lastAutoName: ""

    property alias stepName: nameField.text
    property alias executable: exeField.text
    property alias args: argsField.text
    property alias cwd: cwdField.text
    property string selectedStage: stageCombo.currentValue
    property alias readinessKind: readinessCombo.currentValue
    property alias readinessValue: readinessValueField.text
    property alias timeout: timeoutField.text
    property alias required: reqCheck.checked
    property alias stopOnEnd: stopCheck.checked
    property alias existingPath: existingPathField.text

    function openForAdd(target) {
        isEdit = false
        editIndex = -1
        targetList = target || "before"
        stageCombo.currentIndex = (targetList === "after") ? 1 : 0
        lastAutoName = ""
        nameField.text = ""
        exeField.text = ""
        argsField.text = ""
        cwdField.text = ""
        readinessCombo.currentIndex = 0
        readinessValueField.text = ""
        timeoutField.text = "30"
        reqCheck.checked = true
        stopCheck.checked = true
        existingPathField.text = ""
        open()
    }

    function openForEdit(target, index, data) {
        isEdit = true
        editIndex = index
        targetList = target || (data && data.stage) || "before"
        stageCombo.currentIndex = (targetList === "after") ? 1 : 0
        lastAutoName = ""
        nameField.text = (data && data.name) || ""
        exeField.text = (data && data.command_executable) || ""
        argsField.text = ((data && data.command_args) || []).join(" ")
        cwdField.text = (data && data.command_cwd) || ""

        var kind = (data && data.readiness_kind) || "started"
        if (kind === "started") readinessCombo.currentIndex = 0
        else if (kind === "delay") readinessCombo.currentIndex = 1
        else if (kind === "path") readinessCombo.currentIndex = 2

        readinessValueField.text = data && data.readiness_value !== undefined && data.readiness_value !== null ? String(data.readiness_value) : ""
        timeoutField.text = String((data && data.readiness_timeout) || 30)
        reqCheck.checked = data && data.required !== undefined ? data.required : true
        stopCheck.checked = data && data.stop_on_end !== undefined ? data.stop_on_end : false
        existingPathField.text = (data && data.existing_path) || ""
        open()
    }

    contentItem: ScrollView {
        clip: true
        ColumnLayout {
            width: root.availableWidth
            spacing: 12

            Text {
                text: "Companion Application Details"
                color: "#00b4d8"
                font.bold: true
                font.pixelSize: 16
            }

            // Launch Stage (Pre-launch vs Post-launch)
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Launch Stage:"; color: "#cbd5e1"; Layout.preferredWidth: 110 }
                SimComboBox {
                    id: stageCombo
                    Layout.fillWidth: true
                    textRole: "text"
                    valueRole: "value"
                    model: [
                        { text: "Pre-launch (before simulator starts)", value: "before" },
                        { text: "Post-launch (after simulator starts)", value: "after" }
                    ]
                }
            }

            // Binary / Executable / Flatpak / AppImage
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Binary / App:"; color: "#cbd5e1"; Layout.preferredWidth: 110 }
                TextField {
                    id: exeField
                    placeholderText: "Binary, AppImage, or Flatpak command"
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                    onTextEdited: {
                        if (typeof controller !== "undefined" && controller) {
                            if (nameField.text === "" || nameField.text === root.lastAutoName) {
                                var derived = controller.deriveCompanionName(text)
                                nameField.text = derived
                                root.lastAutoName = derived
                            }
                        }
                    }
                }
                SimButton {
                    text: "Browse…"
                    variant: "secondary"
                    onClicked: {
                        if (typeof controller !== "undefined" && controller) {
                            var p = controller.browseFile("Select Application Executable or AppImage", "All Files (*);;AppImage (*.AppImage *.appimage);;Executables (*)")
                            if (p) {
                                exeField.text = p
                                if (nameField.text === "" || nameField.text === root.lastAutoName) {
                                    var derived = controller.deriveCompanionName(p)
                                    nameField.text = derived
                                    root.lastAutoName = derived
                                }
                            }
                        }
                    }
                }
            }

            // Auto-generated name (can be changed)
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Name:"; color: "#cbd5e1"; Layout.preferredWidth: 110 }
                TextField {
                    id: nameField
                    placeholderText: "Auto-derived from binary, or custom name"
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                }
            }

            // Arguments
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Arguments:"; color: "#cbd5e1"; Layout.preferredWidth: 110 }
                TextField {
                    id: argsField
                    placeholderText: "Arguments separated by spaces (e.g. --tray --port 8080)"
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                }
            }

            // Working directory (optional)
            RowLayout {
                Layout.fillWidth: true
                Text { text: "Working dir:"; color: "#cbd5e1"; Layout.preferredWidth: 110 }
                TextField {
                    id: cwdField
                    placeholderText: "Optional working directory"
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                }
                SimButton {
                    text: "Browse…"
                    variant: "secondary"
                    onClicked: {
                        if (typeof controller !== "undefined" && controller) {
                            var p = controller.browseDirectory("Select Working Directory")
                            if (p) cwdField.text = p
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: "#2e3346" }

            Text {
                text: "Readiness & Lifecycle"
                color: "#00b4d8"
                font.bold: true
                font.pixelSize: 16
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Readiness:"; color: "#cbd5e1"; Layout.preferredWidth: 110 }
                SimComboBox {
                    id: readinessCombo
                    Layout.fillWidth: true
                    textRole: "text"
                    valueRole: "value"
                    model: [
                        { text: "Process Spawned (started)", value: "started" },
                        { text: "Fixed Delay (seconds)", value: "delay" },
                        { text: "Path / Device Appears (path)", value: "path" }
                    ]
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: readinessCombo.currentValue !== "started"
                Text {
                    text: readinessCombo.currentValue === "delay" ? "Delay (sec):" : "Path / Device:"
                    color: "#cbd5e1"
                    Layout.preferredWidth: 110
                }
                TextField {
                    id: readinessValueField
                    placeholderText: readinessCombo.currentValue === "delay" ? "e.g. 2.5" : "e.g. /dev/input/irffb"
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Timeout (sec):"; color: "#cbd5e1"; Layout.preferredWidth: 110 }
                TextField {
                    id: timeoutField
                    text: "30"
                    Layout.preferredWidth: 100
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Presence marker:"; color: "#cbd5e1"; Layout.preferredWidth: 110 }
                TextField {
                    id: existingPathField
                    placeholderText: "Optional path: if exists, skip step and do not own"
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                }
            }

            RowLayout {
                spacing: 24
                CheckBox {
                    id: reqCheck
                    text: "Required step (abort launch if fails)"
                    checked: true
                }
                CheckBox {
                    id: stopCheck
                    text: "Stop application on session end"
                    checked: true
                }
            }
        }
    }
}
