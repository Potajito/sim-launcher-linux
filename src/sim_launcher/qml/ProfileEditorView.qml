import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property var ctrl: null

    RowLayout {
        anchors.fill: parent
        spacing: 16

        // Left sidebar: Profile List
        Rectangle {
            Layout.preferredWidth: 260
            Layout.fillHeight: true
            color: "#161822"
            border.color: "#282c3f"
            border.width: 1
            radius: 8

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Profiles"
                        color: "#f8fafc"
                        font.bold: true
                        font.pixelSize: 15
                    }
                    Item { Layout.fillWidth: true }
                    Button {
                        text: "+ New"
                        onClicked: if (root.ctrl) root.ctrl.newProfile("New Profile")
                    }
                }

                ListView {
                    id: profileListView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: (root.ctrl && root.ctrl.profilesList) ? root.ctrl.profilesList : []
                    spacing: 4

                    delegate: Rectangle {
                        width: profileListView.width
                        height: 54
                        property bool isSelected: root.ctrl && modelData.id === root.ctrl.currentProfileId
                        color: isSelected ? "#24293d" :
                               profileMouse.containsMouse ? "#1c2030" : "transparent"
                        border.color: isSelected ? "#00b4d8" : "#282c3f"
                        border.width: isSelected ? 1 : 0
                        radius: 6

                        MouseArea {
                            id: profileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: if (root.ctrl) root.ctrl.loadProfileById(modelData.id)
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: modelData.name || ""
                                    color: "#f8fafc"
                                    font.bold: root.ctrl && modelData.id === root.ctrl.currentProfileId
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Rectangle {
                                    visible: modelData.is_legacy || false
                                    color: "#312e81"
                                    radius: 3
                                    implicitWidth: 44
                                    implicitHeight: 16
                                    Text {
                                        anchors.centerIn: parent
                                        text: "Default"
                                        color: "#a5b4fc"
                                        font.pixelSize: 9
                                        font.bold: true
                                    }
                                }
                            }

                            Text {
                                text: "Steam App: " + (modelData.app_id || "none")
                                color: "#64748b"
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                // Setup Wizard trigger button
                Button {
                    text: "🧙 Profile Wizard…"
                    Layout.fillWidth: true
                    contentItem: Text {
                        text: "🧙 Profile Wizard…"
                        color: "#00b4d8"
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        color: "#182638"
                        border.color: "#00b4d8"
                        border.width: 1
                        radius: 5
                    }
                    onClicked: {
                        if (typeof configWizardDialog !== "undefined" && configWizardDialog) {
                            configWizardDialog.openWizard()
                        }
                    }
                }

                // Profile action buttons
                RowLayout {
                    Layout.fillWidth: true
                    Button {
                        text: "Duplicate"
                        Layout.fillWidth: true
                        onClicked: if (root.ctrl) root.ctrl.duplicateCurrentProfile("")
                    }
                    Button {
                        text: "Delete"
                        Layout.fillWidth: true
                        onClicked: if (root.ctrl) root.ctrl.deleteCurrentProfile()
                    }
                }

                Button {
                    text: "🏎️ iRacing Template…"
                    Layout.fillWidth: true
                    onClicked: templateDialog.openTemplate()
                }
            }
        }

        // Right Main Area: Profile Configuration
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#161822"
            border.color: "#282c3f"
            border.width: 1
            radius: 8

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                // Top Editor Bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: (root.ctrl && root.ctrl.currentProfileName) ? root.ctrl.currentProfileName : "Profile Editor"
                        color: "#f8fafc"
                        font.bold: true
                        font.pixelSize: 18
                    }

                    Rectangle {
                        visible: root.ctrl ? root.ctrl.isDirty : false
                        color: "#78350f"
                        radius: 4
                        implicitWidth: dirtyText.implicitWidth + 8
                        implicitHeight: 20
                        Text {
                            id: dirtyText
                            anchors.centerIn: parent
                            text: "Unsaved changes"
                            color: "#fde68a"
                            font.pixelSize: 11
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Button {
                        text: "Save Profile"
                        font.bold: true
                        contentItem: Text {
                            text: "Save Profile"
                            color: "#ffffff"
                            font.bold: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: (root.ctrl && root.ctrl.isDirty) ? "#00b4d8" : "#24293d"
                            radius: 4
                        }
                        onClicked: if (root.ctrl) root.ctrl.saveCurrentProfile()
                    }
                }

                // Status banner
                Text {
                    text: (root.ctrl && root.ctrl.statusMessage) ? root.ctrl.statusMessage : ""
                    color: {
                        var msg = (root.ctrl && root.ctrl.statusMessage) ? root.ctrl.statusMessage : ""
                        if (msg.indexOf("Saved") !== -1) return "#34d399"
                        if (msg.indexOf("not saved") !== -1 || msg.indexOf("Error") !== -1) return "#f87171"
                        return "#94a3b8"
                    }
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                TabBar {
                    id: editorTabs
                    Layout.fillWidth: true
                    TabButton { text: "General" }
                    TabButton { text: "Companions" }
                    TabButton { text: "Wrappers" }
                    TabButton { text: "Environment" }
                    TabButton { text: "Raw JSON" }
                }

                StackLayout {
                    currentIndex: editorTabs.currentIndex
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // 1. General Tab
                    ScrollView {
                        clip: true
                        ColumnLayout {
                            width: parent.width
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Profile Name:"; color: "#cbd5e1"; Layout.preferredWidth: 140 }
                                TextField {
                                    text: (root.ctrl && root.ctrl.currentProfileName) ? root.ctrl.currentProfileName : ""
                                    Layout.fillWidth: true
                                    color: "#f8fafc"
                                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                                    onTextEdited: if (root.ctrl) root.ctrl.updateGeneral(text, root.ctrl.currentProfileAppId, root.ctrl.currentProfileSteamExe, root.ctrl.currentProfileTimeout)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Steam App ID:"; color: "#cbd5e1"; Layout.preferredWidth: 140 }
                                TextField {
                                    text: (root.ctrl && root.ctrl.currentProfileAppId) ? root.ctrl.currentProfileAppId : ""
                                    Layout.fillWidth: true
                                    color: "#f8fafc"
                                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                                    onTextEdited: if (root.ctrl) root.ctrl.updateGeneral(root.ctrl.currentProfileName, text, root.ctrl.currentProfileSteamExe, root.ctrl.currentProfileTimeout)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Steam Executable:"; color: "#cbd5e1"; Layout.preferredWidth: 140 }
                                TextField {
                                    text: (root.ctrl && root.ctrl.currentProfileSteamExe) ? root.ctrl.currentProfileSteamExe : ""
                                    Layout.fillWidth: true
                                    color: "#f8fafc"
                                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                                    onTextEdited: if (root.ctrl) root.ctrl.updateGeneral(root.ctrl.currentProfileName, root.ctrl.currentProfileAppId, text, root.ctrl.currentProfileTimeout)
                                }
                                Button {
                                    text: "Browse…"
                                    onClicked: {
                                        if (!root.ctrl) return
                                        var p = root.ctrl.browseFile("Select Steam Executable", "")
                                        if (p) root.ctrl.updateGeneral(root.ctrl.currentProfileName, root.ctrl.currentProfileAppId, p, root.ctrl.currentProfileTimeout)
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Request Timeout (sec):"; color: "#cbd5e1"; Layout.preferredWidth: 140 }
                                TextField {
                                    text: (root.ctrl && root.ctrl.currentProfileTimeout !== undefined) ? String(root.ctrl.currentProfileTimeout) : "30"
                                    Layout.preferredWidth: 120
                                    color: "#f8fafc"
                                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                                    onTextEdited: {
                                        if (!root.ctrl) return
                                        var val = parseFloat(text)
                                        if (!isNaN(val) && val > 0) {
                                            root.ctrl.updateGeneral(root.ctrl.currentProfileName, root.ctrl.currentProfileAppId, root.ctrl.currentProfileSteamExe, val)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 2. Merged Companions Tab (Pre & Post-launch in unified order)
                    ColumnLayout {
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Companion Applications (launch before simulator request or after launch; ordered by execution):"
                                color: "#94a3b8"
                                font.pixelSize: 12
                            }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "+ Add Companion"
                                onClicked: companionDialog.openForAdd("before")
                            }
                        }

                        ListView {
                            id: mergedCompanionsList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: (root.ctrl && root.ctrl.currentProfileCompanions) ? root.ctrl.currentProfileCompanions : []
                            delegate: Rectangle {
                                width: mergedCompanionsList.width
                                height: 50
                                color: "#1e2233"
                                border.color: "#2c3147"
                                radius: 4

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 8

                                    // Stage Badge (Clickable to toggle stage)
                                    Rectangle {
                                        color: modelData.stage === "before" ? "#0e3b43" : "#2e1b4d"
                                        border.color: modelData.stage === "before" ? "#00b4d8" : "#818cf8"
                                        border.width: 1
                                        radius: 4
                                        implicitWidth: stageText.implicitWidth + 12
                                        implicitHeight: 22

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.ctrl) root.ctrl.toggleCompanionStage(modelData.stage, modelData.stage_index)
                                            }
                                        }

                                        Text {
                                            id: stageText
                                            anchors.centerIn: parent
                                            text: modelData.stage === "before" ? "Pre-launch" : "Post-launch"
                                            color: modelData.stage === "before" ? "#38bdf8" : "#c084fc"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                    }

                                    // Companion Name
                                    Text {
                                        text: modelData.name || ""
                                        color: "#f8fafc"
                                        font.bold: true
                                        Layout.preferredWidth: 130
                                        elide: Text.ElideRight
                                    }

                                    // Executable & Args
                                    Text {
                                        text: (modelData.command_executable || "") + " " + ((modelData.command_args || []).join(" "))
                                        color: "#cbd5e1"
                                        font.family: "Monospace"
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    // Required / Optional
                                    Rectangle {
                                        color: modelData.required ? "#3b1e22" : "#212a3d"
                                        radius: 3
                                        implicitWidth: reqMergedText.implicitWidth + 8
                                        implicitHeight: 18
                                        Text {
                                            id: reqMergedText
                                            anchors.centerIn: parent
                                            text: modelData.required ? "Required" : "Optional"
                                            color: modelData.required ? "#fca5a5" : "#93c5fd"
                                            font.pixelSize: 10
                                        }
                                    }

                                    // Reordering buttons: Move Up / Down
                                    Button {
                                        text: "▲"
                                        implicitWidth: 32
                                        implicitHeight: 28
                                        enabled: index > 0
                                        onClicked: if (root.ctrl) root.ctrl.moveCompanionInUnifiedList(index, -1)
                                    }

                                    Button {
                                        text: "▼"
                                        implicitWidth: 32
                                        implicitHeight: 28
                                        enabled: root.ctrl && index < (root.ctrl.currentProfileCompanions.length - 1)
                                        onClicked: if (root.ctrl) root.ctrl.moveCompanionInUnifiedList(index, 1)
                                    }

                                    Button {
                                        text: "Edit"
                                        implicitHeight: 28
                                        onClicked: companionDialog.openForEdit(modelData.stage, modelData.stage_index, modelData)
                                    }

                                    Button {
                                        text: "Delete"
                                        implicitHeight: 28
                                        onClicked: if (root.ctrl) root.ctrl.removeCompanion(modelData.stage, modelData.stage_index)
                                    }
                                }
                            }
                        }
                    }

                    // 3. Wrappers Tab (With clear execution order explanation)
                    ColumnLayout {
                        spacing: 8

                        // Explanation Banner
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: wrapperHelpCol.implicitHeight + 16
                            color: "#182234"
                            border.color: "#2563eb"
                            border.width: 1
                            radius: 6

                            ColumnLayout {
                                id: wrapperHelpCol
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 4

                                RowLayout {
                                    Text {
                                        text: "ℹ️"
                                        font.pixelSize: 14
                                    }
                                    Text {
                                        text: "Wrapper Execution Order (Outermost to Innermost):"
                                        color: "#60a5fa"
                                        font.bold: true
                                        font.pixelSize: 12
                                    }
                                }

                                Text {
                                    text: "Wrappers nest in order. Wrapper #1 runs first and wraps Wrapper #2, which wraps Wrapper #3, which ultimately executes the simulator binary.\nExample: #1 'bwrap' (sandbox) → #2 'irffb-proton' (input/FFB) → Simulator (iRacingSim64DX11.exe)."
                                    color: "#cbd5e1"
                                    font.pixelSize: 11
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Configured Wrappers:"
                                color: "#94a3b8"
                                font.pixelSize: 12
                            }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "+ Add Wrapper"
                                onClicked: wrapperDialog.openForAdd()
                            }
                        }

                        ListView {
                            id: wrapperList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: (root.ctrl && root.ctrl.currentProfileWrappers) ? root.ctrl.currentProfileWrappers : []
                            delegate: Rectangle {
                                width: wrapperList.width
                                height: 48
                                color: "#1e2233"
                                border.color: "#2c3147"
                                radius: 4

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 8

                                    // Outermost / Innermost badge
                                    Rectangle {
                                        color: index === 0 ? "#1e3a8a" : "#282d40"
                                        border.color: index === 0 ? "#3b82f6" : "transparent"
                                        border.width: 1
                                        radius: 3
                                        implicitWidth: wrapNumText.implicitWidth + 10
                                        implicitHeight: 22
                                        Text {
                                            id: wrapNumText
                                            anchors.centerIn: parent
                                            text: index === 0 ? "#1 (Outermost)" :
                                                  (root.ctrl && index === root.ctrl.currentProfileWrappers.length - 1) ? ("#" + (index + 1) + " (Innermost)") : ("#" + (index + 1))
                                            color: index === 0 ? "#93c5fd" : "#94a3b8"
                                            font.bold: true
                                            font.pixelSize: 10
                                        }
                                    }

                                    Text {
                                        text: modelData.executable || ""
                                        color: "#f8fafc"
                                        font.bold: true
                                        Layout.preferredWidth: 160
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: (modelData.args || []).join(" ")
                                        color: "#cbd5e1"
                                        font.family: "Monospace"
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    // Move Up / Down
                                    Button {
                                        text: "▲"
                                        implicitWidth: 32
                                        implicitHeight: 28
                                        enabled: index > 0
                                        onClicked: if (root.ctrl) root.ctrl.moveWrapperStep(index, -1)
                                    }

                                    Button {
                                        text: "▼"
                                        implicitWidth: 32
                                        implicitHeight: 28
                                        enabled: root.ctrl && index < (root.ctrl.currentProfileWrappers.length - 1)
                                        onClicked: if (root.ctrl) root.ctrl.moveWrapperStep(index, 1)
                                    }

                                    Button {
                                        text: "Edit"
                                        implicitHeight: 28
                                        onClicked: wrapperDialog.openForEdit(index, modelData)
                                    }

                                    Button {
                                        text: "Delete"
                                        implicitHeight: 28
                                        onClicked: if (root.ctrl) root.ctrl.removeWrapper(index)
                                    }
                                }
                            }
                        }
                    }

                    // 4. Environment Tab (With popular recommended presets)
                    ColumnLayout {
                        spacing: 8

                        // Recommended Presets Row
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: "Recommended popular environment variables (click to add/apply):"
                                color: "#00b4d8"
                                font.pixelSize: 12
                                font.bold: true
                            }

                            ScrollView {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                contentWidth: presetRow.implicitWidth
                                clip: true

                                RowLayout {
                                    id: presetRow
                                    spacing: 6

                                    Repeater {
                                        model: (root.ctrl && root.ctrl.recommendedEnvVars) ? root.ctrl.recommendedEnvVars : []
                                        delegate: Button {
                                            text: "+ " + modelData.key + "=" + modelData.value
                                            implicitHeight: 28
                                            ToolTip.visible: hovered
                                            ToolTip.text: modelData.desc || ""
                                            ToolTip.delay: 300
                                            onClicked: if (root.ctrl) root.ctrl.applyEnvPreset(modelData.key, modelData.value)
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Configured Variables (\"\" means empty string; Unset removes variable from environment):"
                                color: "#94a3b8"
                                font.pixelSize: 12
                            }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "+ Add Variable"
                                onClicked: if (root.ctrl) root.ctrl.addEnvVar("NEW_VAR", "")
                            }
                        }

                        ListView {
                            id: envList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: (root.ctrl && root.ctrl.currentProfileEnv) ? root.ctrl.currentProfileEnv : []
                            delegate: Rectangle {
                                width: envList.width
                                height: 44
                                color: "#1e2233"
                                border.color: "#2c3147"
                                radius: 4

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 8

                                    TextField {
                                        text: modelData.key || ""
                                        Layout.preferredWidth: 180
                                        color: "#f8fafc"
                                        background: Rectangle { color: "#282d40"; radius: 3 }
                                        onEditingFinished: if (root.ctrl) root.ctrl.updateEnvKey(index, text)
                                    }

                                    Text { text: "="; color: "#64748b"; font.bold: true }

                                    TextField {
                                        text: modelData.value !== null && modelData.value !== undefined ? String(modelData.value) : ""
                                        enabled: !modelData.is_unset
                                        placeholderText: modelData.is_unset ? "(Unset from environment)" : "Value (empty string if blank)"
                                        Layout.fillWidth: true
                                        color: "#f8fafc"
                                        background: Rectangle { color: "#282d40"; radius: 3 }
                                        onEditingFinished: if (root.ctrl) root.ctrl.updateEnvValue(index, text, false)
                                    }

                                    CheckBox {
                                        text: "Unset"
                                        checked: modelData.is_unset || false
                                        onToggled: if (root.ctrl) root.ctrl.updateEnvValue(index, "", checked)
                                    }

                                    Button {
                                        text: "Delete"
                                        onClicked: if (root.ctrl) root.ctrl.removeEnvVar(index)
                                    }
                                }
                            }
                        }
                    }

                    // 5. Raw JSON Tab
                    ColumnLayout {
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Direct JSON representation (edits stay synchronized with visual tabs):"
                                color: "#94a3b8"
                                font.pixelSize: 12
                            }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "Apply JSON"
                                onClicked: if (root.ctrl) root.ctrl.setProfileJson(jsonEditor.text)
                            }
                        }

                        ScrollView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            TextArea {
                                id: jsonEditor
                                text: (root.ctrl && root.ctrl.currentProfileJson) ? root.ctrl.currentProfileJson : ""
                                font.family: "Monospace"
                                font.pixelSize: 11
                                color: "#f8fafc"
                                background: Rectangle { color: "#0f1118"; border.color: "#282d40"; radius: 4 }
                            }
                        }
                    }
                }
            }
        }
    }
}
