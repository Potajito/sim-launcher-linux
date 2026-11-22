import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property var ctrl: null

    function statusColor(state) {
        if (!state || state === "idle") return "#64748b"
        if (state === "preflight" || state === "starting") return "#00b4d8"
        if (state === "waiting_bridge") return "#3b82f6"
        if (state === "acknowledged" || state === "awaiting_end_confirmation") return "#10b981"
        if (state === "uncertain") return "#f59e0b"
        if (state === "stopping") return "#eab308"
        if (state === "finished") return "#10b981"
        if (state === "cancelled") return "#94a3b8"
        if (state === "failed") return "#ef4444"
        return "#64748b"
    }

    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
            width: parent.width
            spacing: 16

            // Profile & Launch Action Card
            Rectangle {
                Layout.fillWidth: true
                color: "#161822"
                border.color: "#282c3f"
                border.width: 1
                radius: 8
                implicitHeight: cardLayout.implicitHeight + 32

                ColumnLayout {
                    id: cardLayout
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            spacing: 4
                            RowLayout {
                                spacing: 8
                                Text {
                                    text: (root.ctrl && root.ctrl.currentProfileName) ? root.ctrl.currentProfileName : "No Profile Selected"
                                    color: "#f8fafc"
                                    font.bold: true
                                    font.pixelSize: 22
                                }
                                Rectangle {
                                    color: "#212433"
                                    border.color: "#373e54"
                                    radius: 4
                                    implicitWidth: appBadgeText.implicitWidth + 12
                                    implicitHeight: 24
                                    Text {
                                        id: appBadgeText
                                        anchors.centerIn: parent
                                        text: "App ID: " + (root.ctrl && root.ctrl.currentProfileAppId ? root.ctrl.currentProfileAppId : "—")
                                        color: "#94a3b8"
                                        font.pixelSize: 13
                                    }
                                }
                            }
                            Text {
                                text: {
                                    var beforeLen = (root.ctrl && root.ctrl.currentProfileBefore) ? root.ctrl.currentProfileBefore.length : 0
                                    var afterLen = (root.ctrl && root.ctrl.currentProfileAfter) ? root.ctrl.currentProfileAfter.length : 0
                                    var wrapLen = (root.ctrl && root.ctrl.currentProfileWrappers) ? root.ctrl.currentProfileWrappers.length : 0
                                    return (beforeLen + afterLen) + " companion(s) • " + wrapLen + " wrapper(s)"
                                }
                                color: "#64748b"
                                font.pixelSize: 14
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Status Badge
                        Rectangle {
                            property string curState: (root.ctrl && root.ctrl.sessionState) ? root.ctrl.sessionState : "idle"
                            color: Qt.rgba(
                                parseInt(statusColor(curState).slice(1, 3), 16) / 255,
                                parseInt(statusColor(curState).slice(3, 5), 16) / 255,
                                parseInt(statusColor(curState).slice(5, 7), 16) / 255,
                                0.15
                            )
                            border.color: statusColor(curState)
                            border.width: 1
                            radius: 14
                            implicitWidth: stateText.implicitWidth + 24
                            implicitHeight: 32

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6
                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: statusColor(parent.parent.curState)
                                }
                                Text {
                                    id: stateText
                                    text: parent.parent.curState.toUpperCase().replace("_", " ")
                                    color: statusColor(parent.parent.curState)
                                    font.bold: true
                                    font.pixelSize: 14
                                }
                            }
                        }
                    }

                    // Status Advice description
                    Rectangle {
                        Layout.fillWidth: true
                        color: "#1c1f2e"
                        border.color: "#2c3147"
                        radius: 6
                        implicitHeight: descText.implicitHeight + 16

                        Text {
                            id: descText
                            anchors.fill: parent
                            anchors.margins: 10
                            text: (root.ctrl && root.ctrl.sessionStateDesc) ? root.ctrl.sessionStateDesc : ""
                            color: "#cbd5e1"
                            font.pixelSize: 15
                            wrapMode: Text.WordWrap
                        }
                    }

                    // Action Buttons Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Button {
                            id: launchBtn
                            text: "Launch Simulator"
                            enabled: root.ctrl ? !root.ctrl.sessionActive : false
                            font.bold: true
                            font.pixelSize: 16
                            implicitHeight: 44
                            Layout.fillWidth: true
                            contentItem: Text {
                                text: launchBtn.text
                                font: launchBtn.font
                                color: launchBtn.enabled ? "#ffffff" : "#64748b"
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                color: launchBtn.enabled ? (launchBtn.down ? "#0284c7" : "#00b4d8") : "#242838"
                                radius: 6
                            }
                            onClicked: if (root.ctrl) root.ctrl.launchSession()
                        }

                        Button {
                            id: cancelBtn
                            text: "Cancel Launch"
                            visible: root.ctrl ? (root.ctrl.sessionActive && (root.ctrl.sessionState === "preflight" || root.ctrl.sessionState === "starting")) : false
                            font.bold: true
                            implicitHeight: 44
                            Layout.preferredWidth: 160
                            contentItem: Text {
                                text: cancelBtn.text
                                font: cancelBtn.font
                                color: "#f8fafc"
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                color: cancelBtn.down ? "#991b1b" : "#dc2626"
                                radius: 6
                            }
                            onClicked: if (root.ctrl) root.ctrl.cancelSession()
                        }

                        Button {
                            id: endBtn
                            text: "End Session & Clean Up"
                            visible: root.ctrl ? (root.ctrl.sessionActive && (root.ctrl.sessionState === "awaiting_end_confirmation" || root.ctrl.sessionState === "uncertain")) : false
                            font.bold: true
                            implicitHeight: 44
                            Layout.preferredWidth: 200
                            contentItem: Text {
                                text: endBtn.text
                                font: endBtn.font
                                color: "#f8fafc"
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                color: endBtn.down ? "#047857" : "#059669"
                                radius: 6
                            }
                            onClicked: if (root.ctrl) root.ctrl.endSession()
                        }
                    }
                }
            }

            // Uncertain State Alert Banner
            Rectangle {
                Layout.fillWidth: true
                visible: root.ctrl ? root.ctrl.sessionState === "uncertain" : false
                color: "#2a1e12"
                border.color: "#f59e0b"
                border.width: 1
                radius: 8
                implicitHeight: uncertainLayout.implicitHeight + 24

                ColumnLayout {
                    id: uncertainLayout
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    RowLayout {
                        spacing: 8
                        Rectangle {
                            width: 20
                            height: 20
                            radius: 10
                            color: "#f59e0b"
                            Text {
                                anchors.centerIn: parent
                                text: "!"
                                color: "#141620"
                                font.bold: true
                                font.pixelSize: 13
                            }
                        }
                        Text {
                            text: "Game / Bridge State is Uncertain"
                            color: "#fbbf24"
                            font.bold: true
                            font.pixelSize: 16
                        }
                    }

                    Text {
                        text: "A Steam launch request was issued, but the launcher cannot reliably determine if the game has exited in Steam or Wine.\n" +
                              "Please check Steam or your game window. When you are finished and the game has closed, click 'End Session & Clean Up' to stop companion applications according to your policy."
                        color: "#fde68a"
                        font.pixelSize: 14
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }
            }

            // Step Progress Card
            Rectangle {
                Layout.fillWidth: true
                color: "#161822"
                border.color: "#282c3f"
                border.width: 1
                radius: 8
                implicitHeight: stepLayout.implicitHeight + 28

                ColumnLayout {
                    id: stepLayout
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10

                    Text {
                        text: "Step Execution Pipeline"
                        color: "#cbd5e1"
                        font.bold: true
                        font.pixelSize: 16
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: (root.ctrl && root.ctrl.sessionSteps) ? root.ctrl.sessionSteps : []
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 36
                                color: "#1c1f2e"
                                border.color: "#2c3147"
                                radius: 4

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    Rectangle {
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: modelData.status === "success" ? "#10b981" :
                                               modelData.status === "running" ? "#00b4d8" :
                                               modelData.status === "failed" ? "#ef4444" :
                                               modelData.status === "skipped" ? "#eab308" : "#64748b"
                                    }

                                    Text {
                                        text: modelData.name || ""
                                        color: "#f8fafc"
                                        font.bold: true
                                        font.pixelSize: 14
                                        Layout.preferredWidth: 160
                                    }

                                    Rectangle {
                                        color: "#282d3f"
                                        radius: 3
                                        implicitWidth: statusPill.implicitWidth + 10
                                        implicitHeight: 22
                                        Text {
                                            id: statusPill
                                            anchors.centerIn: parent
                                            text: (modelData.status || "").toUpperCase()
                                            color: modelData.status === "success" ? "#10b981" :
                                                   modelData.status === "running" ? "#00b4d8" :
                                                   modelData.status === "failed" ? "#ef4444" :
                                                   modelData.status === "skipped" ? "#eab308" : "#94a3b8"
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                    }

                                    Text {
                                        text: modelData.detail || ""
                                        color: "#94a3b8"
                                        font.pixelSize: 13
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Diagnostics Log Window
            Rectangle {
                Layout.fillWidth: true
                color: "#161822"
                border.color: "#282c3f"
                border.width: 1
                radius: 8
                implicitHeight: 280

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Diagnostics Log"
                            color: "#cbd5e1"
                            font.bold: true
                            font.pixelSize: 16
                        }
                        Item { Layout.fillWidth: true }
                        SimButton {
                            text: "Clear"
                            variant: "secondary"
                            implicitHeight: 28
                            onClicked: if (root.ctrl) root.ctrl.clearLogs()
                        }
                        SimButton {
                            text: "Copy"
                            variant: "secondary"
                            implicitHeight: 28
                            onClicked: if (root.ctrl) root.ctrl.copyToClipboard((root.ctrl.sessionLogs || []).join("\n"))
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: "#0b0c10"
                        border.color: "#202330"
                        radius: 4

                        ListView {
                            id: logList
                            anchors.fill: parent
                            anchors.margins: 8
                            clip: true
                            model: (root.ctrl && root.ctrl.sessionLogs) ? root.ctrl.sessionLogs : []
                            delegate: Text {
                                text: modelData
                                color: modelData.indexOf("error") !== -1 || modelData.indexOf("failed") !== -1 ? "#f87171" :
                                       modelData.indexOf("warning") !== -1 ? "#fbbf24" :
                                       modelData.indexOf("accepted") !== -1 || modelData.indexOf("finished with outcome: finished") !== -1 ? "#34d399" : "#cbd5e1"
                                font.family: "Monospace"
                                font.pixelSize: 13
                                wrapMode: Text.WordWrap
                                width: logList.width - 16
                            }
                            onCountChanged: {
                                logList.positionViewAtEnd()
                            }
                        }
                    }
                }
            }
        }
    }
}
