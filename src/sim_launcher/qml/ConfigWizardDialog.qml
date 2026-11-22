import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: root
    title: "Profile Configuration Wizard"
    modal: true
    width: 760
    height: 640
    anchors.centerIn: parent

    background: Rectangle {
        color: "#141722"
        border.color: "#282d40"
        border.width: 1
        radius: 10
    }

    property int currentStep: 0 // 0: Game, 1: Companions, 2: Wrappers, 3: Env, 4: Review

    // Wizard Data Model
    property string selectedAppId: ""
    property string selectedGameName: ""
    property var wizardCompanions: []
    property var wizardWrappers: []
    property var wizardEnv: []
    property string profileName: ""

    // Helper for auto-derived companion name
    property string lastAutoCompanionName: ""

    function openWizard() {
        currentStep = 0
        selectedAppId = ""
        selectedGameName = ""
        wizardCompanions = []
        wizardWrappers = []
        wizardEnv = []
        profileName = ""
        lastAutoCompanionName = ""

        if (typeof controller !== "undefined" && controller) {
            controller.refreshSteamGames()
        }
        open()
    }

    header: Rectangle {
        width: root.width
        height: 64
        color: "#181c2b"
        border.color: "#282d40"
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            Text {
                text: "Setup Wizard"
                color: "#00b4d8"
                font.bold: true
                font.pixelSize: 18
            }

            Rectangle { width: 1; height: 24; color: "#2d3348" }

            // Step breadcrumb indicators
            RowLayout {
                spacing: 8
                Repeater {
                    model: [
                        { label: "1. Game" },
                        { label: "2. Companions" },
                        { label: "3. Wrappers" },
                        { label: "4. Environment" },
                        { label: "5. Review" }
                    ]
                    delegate: Rectangle {
                        width: stepLabel.implicitWidth + 14
                        height: 28
                        radius: 14
                        color: root.currentStep === index ? "#00b4d8" :
                               root.currentStep > index ? "#0e3b43" : "#1f2436"
                        border.color: root.currentStep === index ? "#38bdf8" :
                                      root.currentStep > index ? "#00b4d8" : "transparent"
                        border.width: 1

                        Text {
                            id: stepLabel
                            anchors.centerIn: parent
                            text: modelData.label
                            color: root.currentStep === index ? "#ffffff" :
                                   root.currentStep > index ? "#38bdf8" : "#64748b"
                            font.bold: root.currentStep === index
                            font.pixelSize: 13
                        }
                    }
                }
            }
        }
    }

    contentItem: StackLayout {
        currentIndex: root.currentStep
        anchors.fill: parent

        // ==========================================
        // STEP 1: Select Steam Game
        // ==========================================
        ColumnLayout {
            spacing: 12

            Text {
                text: "Select a Steam Game"
                color: "#f8fafc"
                font.bold: true
                font.pixelSize: 18
            }

            Text {
                text: "Choose an installed Steam game (both native Linux and Proton titles are shown), or enter an App ID manually:"
                color: "#94a3b8"
                font.pixelSize: 14
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                TextField {
                    id: gameSearchField
                    placeholderText: "Filter games by name or App ID…"
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                }

                CheckBox {
                    id: showToolsCheck
                    text: "Show runtimes & tools"
                    checked: false
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#10121a"
                border.color: "#282c3f"
                border.width: 1
                radius: 6
                clip: true

                ListView {
                    id: gamesList
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 4
                    clip: true

                    model: {
                        if (typeof controller === "undefined" || !controller || !controller.steamGamesList) return []
                        var raw = controller.steamGamesList
                        var query = gameSearchField.text.trim().toLowerCase()
                        var includeTools = showToolsCheck.checked

                        var res = []
                        for (var i = 0; i < raw.length; i++) {
                            var g = raw[i]
                            if (!includeTools && g.is_tool) continue
                            if (query) {
                                var matchName = (g.name || "").toLowerCase().indexOf(query) !== -1
                                var matchId = (g.app_id || "").toLowerCase().indexOf(query) !== -1
                                if (!matchName && !matchId) continue
                            }
                            res.push(g)
                        }
                        return res
                    }

                    delegate: Rectangle {
                        width: gamesList.width
                        height: 44
                        radius: 4
                        property bool isSelected: root.selectedAppId === modelData.app_id
                        color: isSelected ? "#1e3a5f" : gameMouse.containsMouse ? "#1c2030" : "transparent"
                        border.color: isSelected ? "#00b4d8" : "#282c3f"
                        border.width: isSelected ? 1 : 0

                        MouseArea {
                            id: gameMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                root.selectedAppId = modelData.app_id
                                root.selectedGameName = modelData.name
                                manualAppIdField.text = modelData.app_id
                                manualNameField.text = modelData.name
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 10

                            Text {
                                text: modelData.name || ""
                                color: "#f8fafc"
                                font.bold: isSelected
                                font.pixelSize: 15
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                visible: modelData.is_tool || false
                                color: "#3730a3"
                                radius: 3
                                implicitWidth: toolText.implicitWidth + 8
                                implicitHeight: 20
                                Text {
                                    id: toolText
                                    anchors.centerIn: parent
                                    text: "Tool/Runtime"
                                    color: "#c7d2fe"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                color: "#1e2436"
                                radius: 3
                                implicitWidth: appIdText.implicitWidth + 10
                                implicitHeight: 22
                                Text {
                                    id: appIdText
                                    anchors.centerIn: parent
                                    text: "App ID: " + (modelData.app_id || "")
                                    color: "#94a3b8"
                                    font.family: "Monospace"
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }
            }

            // Manual fallback inputs
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text { text: "Manual Entry:"; color: "#cbd5e1"; font.bold: true }
                TextField {
                    id: manualAppIdField
                    placeholderText: "App ID (e.g. 266410)"
                    Layout.preferredWidth: 140
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                    onTextEdited: root.selectedAppId = text.trim()
                }
                TextField {
                    id: manualNameField
                    placeholderText: "Game Name (e.g. iRacing)"
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                    onTextEdited: root.selectedGameName = text.trim()
                }
            }
        }

        // ==========================================
        // STEP 2: Companion Applications
        // ==========================================
        ColumnLayout {
            spacing: 10

            Text {
                text: "Companion Applications"
                color: "#f8fafc"
                font.bold: true
                font.pixelSize: 18
            }

            Text {
                text: "Select companion apps to launch before or after the simulator (telemetry, overlays, FFB, wheel tools):"
                color: "#94a3b8"
                font.pixelSize: 14
            }

            // Companion Input Box
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: compForm.implicitHeight + 16
                color: "#181d2c"
                border.color: "#2e3346"
                border.width: 1
                radius: 6

                ColumnLayout {
                    id: compForm
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Binary / App:"; color: "#cbd5e1"; Layout.preferredWidth: 100 }
                        TextField {
                            id: wizCompBin
                            placeholderText: "Executable, AppImage, or Flatpak command"
                            Layout.fillWidth: true
                            color: "#f8fafc"
                            background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                            onTextEdited: {
                                if (typeof controller !== "undefined" && controller) {
                                    if (wizCompName.text === "" || wizCompName.text === root.lastAutoCompanionName) {
                                        var derived = controller.deriveCompanionName(text)
                                        wizCompName.text = derived
                                        root.lastAutoCompanionName = derived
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
                                        wizCompBin.text = p
                                        if (wizCompName.text === "" || wizCompName.text === root.lastAutoCompanionName) {
                                            var derived = controller.deriveCompanionName(p)
                                            wizCompName.text = derived
                                            root.lastAutoCompanionName = derived
                                        }
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Name:"; color: "#cbd5e1"; Layout.preferredWidth: 100 }
                        TextField {
                            id: wizCompName
                            placeholderText: "Auto-derived or custom companion name"
                            Layout.fillWidth: true
                            color: "#f8fafc"
                            background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                        }
                        Text { text: "Stage:"; color: "#cbd5e1" }
                        SimComboBox {
                            id: wizCompStage
                            Layout.preferredWidth: 160
                            textRole: "text"
                            valueRole: "value"
                            model: [
                                { text: "Pre-launch", value: "before" },
                                { text: "Post-launch", value: "after" }
                            ]
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Arguments:"; color: "#cbd5e1"; Layout.preferredWidth: 100 }
                        TextField {
                            id: wizCompArgs
                            placeholderText: "Arguments separated by spaces"
                            Layout.fillWidth: true
                            color: "#f8fafc"
                            background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                        }
                        Text { text: "Working dir:"; color: "#cbd5e1" }
                        TextField {
                            id: wizCompCwd
                            placeholderText: "Optional"
                            Layout.preferredWidth: 160
                            color: "#f8fafc"
                            background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                        }
                        SimButton {
                            text: "+ Add"
                            variant: "primary"
                            onClicked: {
                                var bin = wizCompBin.text.trim()
                                if (!bin) return
                                var name = wizCompName.text.trim() || (typeof controller !== "undefined" && controller ? controller.deriveCompanionName(bin) : "Companion")
                                var args = wizCompArgs.text.trim() ? wizCompArgs.text.trim().split(/\s+/) : []
                                var cwd = wizCompCwd.text.trim() || null
                                var stage = wizCompStage.currentValue || "before"

                                var arr = root.wizardCompanions.slice()
                                arr.push({
                                    name: name,
                                    command_executable: bin,
                                    command_args: args,
                                    command_cwd: cwd,
                                    stage: stage,
                                    readiness_kind: "started",
                                    readiness_value: null,
                                    readiness_timeout: 30.0,
                                    required: true,
                                    stop_on_end: true,
                                    existing_path: null
                                })
                                root.wizardCompanions = arr

                                wizCompBin.text = ""
                                wizCompName.text = ""
                                wizCompArgs.text = ""
                                wizCompCwd.text = ""
                                root.lastAutoCompanionName = ""
                            }
                        }
                    }
                }
            }

            // List of added companions
            Text {
                text: "Configured Companions (" + root.wizardCompanions.length + "):"
                color: "#94a3b8"
                font.bold: true
                font.pixelSize: 14
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#10121a"
                border.color: "#282c3f"
                border.width: 1
                radius: 6
                clip: true

                ListView {
                    id: addedCompList
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 4
                    model: root.wizardCompanions
                    delegate: Rectangle {
                        width: addedCompList.width
                        height: 40
                        color: "#1e2233"
                        radius: 4

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 8

                            Rectangle {
                                color: modelData.stage === "before" ? "#0e3b43" : "#2e1b4d"
                                border.color: modelData.stage === "before" ? "#00b4d8" : "#818cf8"
                                border.width: 1
                                radius: 3
                                implicitWidth: compStageText.implicitWidth + 8
                                implicitHeight: 22
                                Text {
                                    id: compStageText
                                    anchors.centerIn: parent
                                    text: modelData.stage === "before" ? "Pre-launch" : "Post-launch"
                                    color: modelData.stage === "before" ? "#38bdf8" : "#c084fc"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            Text {
                                text: modelData.name || ""
                                color: "#f8fafc"
                                font.bold: true
                                Layout.preferredWidth: 120
                                elide: Text.ElideRight
                            }

                            Text {
                                text: (modelData.command_executable || "") + " " + ((modelData.command_args || []).join(" "))
                                color: "#cbd5e1"
                                font.family: "Monospace"
                                font.pixelSize: 13
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            SimButton {
                                text: "Remove"
                                variant: "danger"
                                implicitHeight: 26
                                onClicked: {
                                    var arr = root.wizardCompanions.slice()
                                    arr.splice(index, 1)
                                    root.wizardCompanions = arr
                                }
                            }
                        }
                    }
                }
            }
        }

        // ==========================================
        // STEP 3: Simulator Wrappers
        // ==========================================
        ColumnLayout {
            spacing: 10

            Text {
                text: "Simulator Wrappers"
                color: "#f8fafc"
                font.bold: true
                font.pixelSize: 18
            }

            // Explanation box for outermost-to-innermost ordering
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: wizWrapHelp.implicitHeight + 16
                color: "#182234"
                border.color: "#2563eb"
                border.width: 1
                radius: 6

                ColumnLayout {
                    id: wizWrapHelp
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        spacing: 6
                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            color: "#2563eb"
                            Text {
                                anchors.centerIn: parent
                                text: "i"
                                color: "#ffffff"
                                font.bold: true
                                font.pixelSize: 12
                            }
                        }
                        Text {
                            text: "How Simulator Wrapper Ordering Works:"
                            color: "#60a5fa"
                            font.bold: true
                            font.pixelSize: 14
                        }
                    }

                    Text {
                        text: "Wrappers wrap each other in order from outermost to innermost:\n• Wrapper #1 is executed first and wraps all subsequent wrappers (e.g. bwrap sandbox).\n• Wrapper #2 runs inside #1 (e.g. irffb-proton FFB translation or gamemoderun).\n• The innermost wrapper runs the game executable directly."
                        color: "#cbd5e1"
                        font.pixelSize: 13
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }
            }

            // Wrapper input form
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: wrapForm.implicitHeight + 16
                color: "#181d2c"
                border.color: "#2e3346"
                border.width: 1
                radius: 6

                ColumnLayout {
                    id: wrapForm
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Executable:"; color: "#cbd5e1"; Layout.preferredWidth: 100 }
                        TextField {
                            id: wizWrapExe
                            placeholderText: "Binary or AppImage (e.g. /usr/bin/bwrap or /opt/irffb-proton)"
                            Layout.fillWidth: true
                            color: "#f8fafc"
                            background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                        }
                        SimButton {
                            text: "Browse…"
                            variant: "secondary"
                            onClicked: {
                                if (typeof controller !== "undefined" && controller) {
                                    var p = controller.browseFile("Select Wrapper Executable", "All Files (*);;Executables (*)")
                                    if (p) wizWrapExe.text = p
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Arguments:"; color: "#cbd5e1"; Layout.preferredWidth: 100 }
                        TextField {
                            id: wizWrapArgs
                            placeholderText: "Arguments separated by spaces"
                            Layout.fillWidth: true
                            color: "#f8fafc"
                            background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                        }
                        SimButton {
                            text: "+ Add Wrapper"
                            variant: "primary"
                            onClicked: {
                                var exe = wizWrapExe.text.trim()
                                if (!exe) return
                                var args = wizWrapArgs.text.trim() ? wizWrapArgs.text.trim().split(/\s+/) : []
                                var arr = root.wizardWrappers.slice()
                                arr.push({ executable: exe, args: args })
                                root.wizardWrappers = arr
                                wizWrapExe.text = ""
                                wizWrapArgs.text = ""
                            }
                        }
                    }
                }
            }

            // Wrapper reorderable list
            Text {
                text: "Wrapper Chain (" + root.wizardWrappers.length + "):"
                color: "#94a3b8"
                font.bold: true
                font.pixelSize: 14
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#10121a"
                border.color: "#282c3f"
                border.width: 1
                radius: 6
                clip: true

                ListView {
                    id: addedWrapList
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 4
                    model: root.wizardWrappers
                    delegate: Rectangle {
                        width: addedWrapList.width
                        height: 42
                        color: "#1e2233"
                        radius: 4

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 8

                            Rectangle {
                                color: index === 0 ? "#1e3a8a" : "#282d40"
                                border.color: index === 0 ? "#3b82f6" : "transparent"
                                border.width: 1
                                radius: 3
                                implicitWidth: wBadgeText.implicitWidth + 8
                                implicitHeight: 22
                                Text {
                                    id: wBadgeText
                                    anchors.centerIn: parent
                                    text: index === 0 ? "#1 (Outermost)" :
                                          index === root.wizardWrappers.length - 1 ? ("#" + (index + 1) + " (Innermost)") : ("#" + (index + 1))
                                    color: index === 0 ? "#93c5fd" : "#94a3b8"
                                    font.bold: true
                                    font.pixelSize: 11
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
                                font.pixelSize: 13
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            SimButton {
                                text: "▲"
                                implicitWidth: 28
                                implicitHeight: 26
                                enabled: index > 0
                                onClicked: {
                                    var arr = root.wizardWrappers.slice()
                                    var tmp = arr[index]
                                    arr[index] = arr[index - 1]
                                    arr[index - 1] = tmp
                                    root.wizardWrappers = arr
                                }
                            }

                            SimButton {
                                text: "▼"
                                implicitWidth: 28
                                implicitHeight: 26
                                enabled: index < root.wizardWrappers.length - 1
                                onClicked: {
                                    var arr = root.wizardWrappers.slice()
                                    var tmp = arr[index]
                                    arr[index] = arr[index + 1]
                                    arr[index + 1] = tmp
                                    root.wizardWrappers = arr
                                }
                            }

                            SimButton {
                                text: "Remove"
                                variant: "danger"
                                implicitHeight: 26
                                onClicked: {
                                    var arr = root.wizardWrappers.slice()
                                    arr.splice(index, 1)
                                    root.wizardWrappers = arr
                                }
                            }
                        }
                    }
                }
            }
        }

        // ==========================================
        // STEP 4: Environment Variables
        // ==========================================
        ColumnLayout {
            spacing: 10

            Text {
                text: "Environment Variables"
                color: "#f8fafc"
                font.bold: true
                font.pixelSize: 18
            }

            // Recommended presets
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Text {
                    text: "Recommended popular gaming & simulation variables (click to add):"
                    color: "#00b4d8"
                    font.pixelSize: 14
                    font.bold: true
                }

                ScrollView {
                    Layout.fillWidth: true
                    implicitWidth: 0
                    Layout.preferredHeight: 38
                    contentWidth: wizPresetRow.implicitWidth
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AsNeeded
                    ScrollBar.vertical.policy: ScrollBar.AlwaysOff

                    Row {
                        id: wizPresetRow
                        spacing: 6

                        Repeater {
                            model: (typeof controller !== "undefined" && controller && controller.recommendedEnvVars) ? controller.recommendedEnvVars : []
                            delegate: SimButton {
                                text: "+ " + modelData.key + "=" + modelData.value
                                implicitHeight: 28
                                font.pixelSize: 13
                                ToolTip.visible: hovered
                                ToolTip.text: modelData.desc || ""
                                ToolTip.delay: 300
                                onClicked: {
                                    var arr = root.wizardEnv.slice()
                                    var found = false
                                    for (var i = 0; i < arr.length; i++) {
                                        if (arr[i].key === modelData.key) {
                                            arr[i].value = modelData.value
                                            arr[i].is_unset = false
                                            found = true
                                            break
                                        }
                                    }
                                    if (!found) {
                                        arr.push({ key: modelData.key, value: modelData.value, is_unset: false })
                                    }
                                    root.wizardEnv = arr
                                }
                            }
                        }
                    }
                }
            }

            // Custom variable input
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                TextField {
                    id: wizEnvKey
                    placeholderText: "VARIABLE_NAME"
                    Layout.preferredWidth: 200
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                }

                Text { text: "="; color: "#64748b"; font.bold: true }

                TextField {
                    id: wizEnvVal
                    placeholderText: wizEnvUnset.checked ? "(Unset from environment)" : "Value (\"\" for empty)"
                    enabled: !wizEnvUnset.checked
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                }

                CheckBox {
                    id: wizEnvUnset
                    text: "Unset"
                }

                SimButton {
                    text: "+ Add"
                    variant: "primary"
                    onClicked: {
                        var k = wizEnvKey.text.trim()
                        if (!k) return
                        var arr = root.wizardEnv.slice()
                        var found = false
                        for (var i = 0; i < arr.length; i++) {
                            if (arr[i].key === k) {
                                arr[i].value = wizEnvUnset.checked ? "" : wizEnvVal.text
                                arr[i].is_unset = wizEnvUnset.checked
                                found = true
                                break
                            }
                        }
                        if (!found) {
                            arr.push({ key: k, value: wizEnvUnset.checked ? "" : wizEnvVal.text, is_unset: wizEnvUnset.checked })
                        }
                        root.wizardEnv = arr
                        wizEnvKey.text = ""
                        wizEnvVal.text = ""
                        wizEnvUnset.checked = false
                    }
                }
            }

            // Configured variables list
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#10121a"
                border.color: "#282c3f"
                border.width: 1
                radius: 6
                clip: true

                ListView {
                    id: addedEnvList
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 4
                    model: root.wizardEnv
                    delegate: Rectangle {
                        width: addedEnvList.width
                        height: 40
                        color: "#1e2233"
                        radius: 4

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 8

                            Text {
                                text: modelData.key || ""
                                color: "#f8fafc"
                                font.bold: true
                                Layout.preferredWidth: 200
                            }

                            Text { text: "="; color: "#64748b"; font.bold: true }

                            Text {
                                text: modelData.is_unset ? "(Unset)" : ("\"" + (modelData.value || "") + "\"")
                                color: modelData.is_unset ? "#f87171" : "#38bdf8"
                                font.family: "Monospace"
                                Layout.fillWidth: true
                            }

                            SimButton {
                                text: "Remove"
                                variant: "danger"
                                implicitHeight: 26
                                onClicked: {
                                    var arr = root.wizardEnv.slice()
                                    arr.splice(index, 1)
                                    root.wizardEnv = arr
                                }
                            }
                        }
                    }
                }
            }
        }

        // ==========================================
        // STEP 5: Review & Save
        // ==========================================
        ColumnLayout {
            spacing: 12

            Text {
                text: "Review & Create Profile"
                color: "#f8fafc"
                font.bold: true
                font.pixelSize: 18
            }

            Text {
                text: "Review your configuration summary before creating the simulator profile:"
                color: "#94a3b8"
                font.pixelSize: 14
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Profile Name:"; color: "#cbd5e1"; Layout.preferredWidth: 120 }
                TextField {
                    id: finalProfileName
                    text: root.profileName || root.selectedGameName || "New Profile"
                    Layout.fillWidth: true
                    color: "#f8fafc"
                    background: Rectangle { color: "#212433"; border.color: "#373e54"; radius: 4 }
                    onTextEdited: root.profileName = text
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#181d2c"
                border.color: "#2e3346"
                border.width: 1
                radius: 6

                ScrollView {
                    anchors.fill: parent
                    anchors.margins: 12
                    clip: true

                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        // Game info
                        RowLayout {
                            spacing: 8
                            Text { text: "Target Game:"; color: "#00b4d8"; font.bold: true }
                            Text { text: (root.selectedGameName || "Custom") + " (App ID: " + (root.selectedAppId || "none") + ")"; color: "#f8fafc" }
                        }

                        // Companions info
                        ColumnLayout {
                            spacing: 4
                            RowLayout {
                                spacing: 8
                                Text { text: "Companions (" + root.wizardCompanions.length + "):"; color: "#00b4d8"; font.bold: true }
                            }
                            Repeater {
                                model: root.wizardCompanions
                                delegate: Text {
                                    text: "  • [" + (modelData.stage === "before" ? "Pre-launch" : "Post-launch") + "] " + modelData.name + ": " + modelData.command_executable
                                    color: "#cbd5e1"
                                    font.pixelSize: 13
                                }
                            }
                        }

                        // Wrappers info
                        ColumnLayout {
                            spacing: 4
                            RowLayout {
                                spacing: 8
                                Text { text: "Simulator Wrappers (" + root.wizardWrappers.length + "):"; color: "#00b4d8"; font.bold: true }
                            }
                            Repeater {
                                model: root.wizardWrappers
                                delegate: Text {
                                    text: "  #" + (index + 1) + " " + modelData.executable + " " + (modelData.args || []).join(" ")
                                    color: "#cbd5e1"
                                    font.pixelSize: 13
                                }
                            }
                        }

                        // Env vars info
                        ColumnLayout {
                            spacing: 4
                            RowLayout {
                                spacing: 8
                                Text { text: "Environment Variables (" + root.wizardEnv.length + "):"; color: "#00b4d8"; font.bold: true }
                            }
                            Repeater {
                                model: root.wizardEnv
                                delegate: Text {
                                    text: "  • " + modelData.key + "=" + (modelData.is_unset ? "(Unset)" : modelData.value)
                                    color: "#cbd5e1"
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    footer: Rectangle {
        width: root.width
        height: 54
        color: "#181c2b"
        border.color: "#282d40"
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            SimButton {
                text: "Cancel"
                variant: "secondary"
                onClicked: root.close()
            }

            Item { Layout.fillWidth: true }

            SimButton {
                text: "Previous"
                variant: "secondary"
                enabled: root.currentStep > 0
                onClicked: root.currentStep--
            }

            SimButton {
                id: nextOrFinishBtn
                text: root.currentStep === 4 ? "Create Profile" : "Next"
                variant: "primary"
                customColor: !enabled ? "#1c2030" : (root.currentStep === 4 ? (down ? "#047857" : (hovered ? "#10b981" : "#059669")) : "transparent")
                enabled: root.currentStep !== 0 || (root.selectedAppId.length > 0)
                onClicked: {
                    if (root.currentStep < 4) {
                        root.currentStep++
                    } else {
                        // Finish & Create Profile
                        var beforeList = []
                        var afterList = []
                        for (var i = 0; i < root.wizardCompanions.length; i++) {
                            var c = root.wizardCompanions[i]
                            if (c.stage === "before") beforeList.push(c)
                            else afterList.push(c)
                        }

                        var profileData = {
                            name: root.profileName || root.selectedGameName || "New Profile",
                            app_id: root.selectedAppId,
                            steam_executable: "",
                            request_timeout: 30.0,
                            environment: root.wizardEnv,
                            wrappers: root.wizardWrappers,
                            before: beforeList,
                            after: afterList
                        }

                        if (typeof controller !== "undefined" && controller) {
                            controller.createProfileFromWizard(profileData)
                        }
                        root.close()
                    }
                }
            }
        }
    }
}
