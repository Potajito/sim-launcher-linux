import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    color: "#0e1015"
    anchors.fill: parent

    property var ctrl: (typeof controller !== "undefined" && controller !== null) ? controller : null

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Header Navigation Bar
        Rectangle {
            Layout.fillWidth: true
            height: 56
            color: "#141620"
            border.color: "#222636"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 16

                // App Brand / Title
                RowLayout {
                    spacing: 8
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 6
                        color: "#e63946"
                        Text {
                            anchors.centerIn: parent
                            text: "🏎️"
                            font.pixelSize: 14
                        }
                    }
                    Text {
                        text: "SIM LAUNCHER"
                        color: "#f8fafc"
                        font.bold: true
                        font.pixelSize: 15
                        font.letterSpacing: 1.2
                    }
                }

                Rectangle { width: 1; height: 24; color: "#2d3348" }

                // Quick Profile Selector & Wizard Trigger
                RowLayout {
                    spacing: 8
                    Text {
                        text: "Profile:"
                        color: "#94a3b8"
                        font.pixelSize: 12
                    }
                    ComboBox {
                        id: quickProfileCombo
                        Layout.preferredWidth: 190
                        textRole: "name"
                        valueRole: "id"
                        model: root.ctrl ? root.ctrl.profilesList : []
                        currentIndex: root.ctrl ? root.ctrl.currentProfileIndex : 0
                        onActivated: function(index) {
                            if (!root.ctrl) return
                            var item = model[index]
                            if (item && item.id) {
                                root.ctrl.loadProfileById(item.id)
                            }
                        }
                    }

                    Button {
                        text: "🧙 Setup Wizard"
                        contentItem: Text {
                            text: "🧙 Setup Wizard"
                            color: "#00b4d8"
                            font.bold: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: "#162334"
                            border.color: "#00b4d8"
                            border.width: 1
                            radius: 4
                        }
                        onClicked: configWizardDialog.openWizard()
                    }
                }

                Item { Layout.fillWidth: true }

                // Main Navigation Tabs
                RowLayout {
                    spacing: 4

                    Repeater {
                        model: [
                            { name: "Session", icon: "🚀" },
                            { name: "Profiles", icon: "⚙️" },
                            { name: "Preflight", icon: "🔍" },
                            { name: "Steam Setup", icon: "🛠️" }
                        ]
                        delegate: Rectangle {
                            width: tabBtnLayout.implicitWidth + 24
                            height: 36
                            radius: 6
                            color: mainStack.currentIndex === index ? "#00b4d8" :
                                   tabMouse.containsMouse ? "#212536" : "transparent"

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: mainStack.currentIndex = index
                            }

                            RowLayout {
                                id: tabBtnLayout
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: modelData.icon
                                    font.pixelSize: 13
                                }
                                Text {
                                    text: modelData.name
                                    color: mainStack.currentIndex === index ? "#ffffff" : "#cbd5e1"
                                    font.bold: mainStack.currentIndex === index
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }
            }
        }

        // View Content Area
        StackLayout {
            id: mainStack
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 16
            currentIndex: 0

            SessionView { id: sessionTab; ctrl: root.ctrl }
            ProfileEditorView { id: profileTab; ctrl: root.ctrl }
            PreflightView { id: preflightTab; ctrl: root.ctrl }
            SetupView { id: setupTab; ctrl: root.ctrl }
        }
    }

    // Modal Dialogs
    CompanionDialog {
        id: companionDialog
        onAccepted: {
            if (!root.ctrl) return
            var stepData = {
                name: stepName,
                command_executable: executable,
                command_args: args ? args.trim().split(/\s+/) : [],
                command_cwd: cwd || null,
                readiness_kind: readinessKind,
                readiness_value: readinessKind === "delay" ? (parseFloat(readinessValue) || 0) : (readinessValue || null),
                readiness_timeout: parseFloat(timeout) || 30.0,
                required: required,
                stop_on_end: stopOnEnd,
                existing_path: existingPath || null
            }
            if (isEdit) {
                root.ctrl.updateCompanion(targetList, editIndex, selectedStage, stepData)
            } else {
                root.ctrl.addCompanion(selectedStage, stepData)
            }
        }
    }

    WrapperDialog {
        id: wrapperDialog
        onAccepted: {
            if (!root.ctrl) return
            var wData = {
                executable: executable,
                args: args ? args.trim().split(/\s+/) : []
            }
            if (isEdit) {
                root.ctrl.updateWrapper(editIndex, wData)
            } else {
                root.ctrl.addWrapper(wData)
            }
        }
    }

    TemplateDialog {
        id: templateDialog
        onAccepted: {
            if (root.ctrl) {
                root.ctrl.applyIracingTemplate(hostsPath, wrapperPath, profileName)
            }
        }
    }

    ReviewBundleDialog {
        id: reviewBundleDialog
        onAccepted: {
            if (root.ctrl) {
                root.ctrl.generateReviewBundle(bundleDir, originalOptions)
            }
        }
    }

    ConfigWizardDialog {
        id: configWizardDialog
    }
}
