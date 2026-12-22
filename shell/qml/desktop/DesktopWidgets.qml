// Atmospheric Borderless Editorial Desktop Widgets (100% real data — zero fake values)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    signal launchApp(string appId)
    signal openSpotlight()
    signal lockRequested()

    // CENTER-TOP: Giant luminous atmospheric clock & full date
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.085)
        spacing: 2
        visible: luna.showHeroClock

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: luna.fullDateText
            color: Theme.withAlpha(Theme.accentHero, 0.88)
            font.family: Theme.uiFont
            font.pixelSize: 18
            font.weight: Font.Medium
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: luna.clockText
            color: Theme.accentHero
            font.family: Theme.uiFont
            font.pixelSize: 108
            font.weight: Font.Black
        }
    }

    // LEFT COLUMN: Real Tasks, Recent Files, Quiet Privacy Status
    ColumnLayout {
        anchors.left: parent.left
        anchors.leftMargin: 36
        anchors.top: parent.top
        anchors.topMargin: 44
        width: 268
        spacing: 28

        // TASKS (real persisted checklist at ~/.config/lunaos/tasks.json)
        ColumnLayout {
            Layout.fillWidth: true
            visible: luna.showTasksWidget
            spacing: 9

            Text {
                text: "TASKS"
                color: Theme.withAlpha(Theme.accentHero, 0.78)
                font.family: Theme.monoFont
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1.6
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.withAlpha(Theme.accentHero, 0.22) }

            Text {
                visible: tasksService.tasks.length === 0
                text: "No tasks yet — add one below."
                color: Theme.textDim
                font.pixelSize: 12
            }

            Repeater {
                model: tasksService.tasks
                delegate: RowLayout {
                    Layout.fillWidth: true
                    spacing: 9

                    Rectangle {
                        width: 14; height: 14; radius: 7
                        color: modelData.done ? Theme.accent : "transparent"
                        border.color: modelData.done ? Theme.accent : Theme.withAlpha(Theme.text, 0.55)
                        border.width: 1.5
                        TapHandler { onTapped: tasksService.toggleTask(index) }
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: modelData.title
                        color: modelData.done ? Theme.textDim : Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        font.strikeout: modelData.done
                        TapHandler { onTapped: tasksService.toggleTask(index) }
                    }

                    Text {
                        text: "×"
                        color: Theme.textDim
                        font.pixelSize: 13
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: tasksService.removeTask(index) }
                    }
                }
            }

            // Minimal borderless add-task input
            Rectangle {
                Layout.fillWidth: true
                height: 30
                radius: 15
                color: Theme.withAlpha(Theme.desktopBg, 0.34)
                border.color: Theme.withAlpha(Theme.accentHero, 0.20)
                border.width: 1

                TextInput {
                    id: taskInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    onAccepted: {
                        if (text.trim().length > 0) {
                            tasksService.addTask(text)
                            text = ""
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "+ Add task"
                        color: Theme.textDim
                        font.pixelSize: 12
                        visible: parent.text.length === 0
                    }
                }
            }
        }

        // FILES (real entries from FilesService)
        ColumnLayout {
            Layout.fillWidth: true
            visible: luna.showFilesWidget
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "FILES"
                    color: Theme.withAlpha(Theme.accentHero, 0.78)
                    font.family: Theme.monoFont
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    font.letterSpacing: 1.6
                }
                Text {
                    text: "Open →"
                    color: Theme.textDim
                    font.family: Theme.monoFont
                    font.pixelSize: 10
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.launchApp("files") }
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.withAlpha(Theme.accentHero, 0.22) }

            Text {
                visible: filesService.entries.length === 0
                text: "Empty folder"
                color: Theme.textDim
                font.family: Theme.uiFont
                font.pixelSize: 12
            }

            Repeater {
                model: Math.min(4, filesService.entries.length)
                delegate: RowLayout {
                    Layout.fillWidth: true
                    spacing: 9
                    readonly property var entry: filesService.entries[index]
                    Rectangle {
                        width: 6; height: 6; radius: 3
                        color: entry.isDir ? Theme.accent : Theme.accentSecondary
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: entry.name
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                    }
                    Text {
                        text: entry.size
                        color: Theme.textDim
                        font.family: Theme.monoFont
                        font.pixelSize: 10
                    }
                    TapHandler { onTapped: root.launchApp("files") }
                }
            }
        }

        // PRIVACY (real active grant/capture status)
        ColumnLayout {
            Layout.fillWidth: true
            visible: luna.showPrivacyWidget
            spacing: 6

            Text {
                text: "PRIVACY"
                color: Theme.withAlpha(Theme.accentHero, 0.78)
                font.family: Theme.monoFont
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1.6
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.withAlpha(Theme.accentHero, 0.22) }

            RowLayout {
                spacing: 8
                Rectangle {
                    width: 7; height: 7; radius: 4
                    color: broker.activeCaptureCount > 0 ? Theme.warn : Theme.ok
                }
                Text {
                    text: broker.activeCaptureCount > 0
                        ? broker.activeCaptureCount + " active capture(s)"
                        : "No active captures"
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                }
            }
            Text {
                text: broker.activeGrantCount === 0
                    ? "0 active permissions"
                    : broker.activeGrantCount + " active permission(s)"
                color: Theme.textDim
                font.family: Theme.monoFont
                font.pixelSize: 11
                TapHandler { onTapped: root.launchApp("privacy") }
            }
        }
    }

    // RIGHT COLUMN: Real Linux System Meters + Session + Palette Switcher
    ColumnLayout {
        anchors.right: parent.right
        anchors.rightMargin: 36
        anchors.top: parent.top
        anchors.topMargin: 44
        width: 276
        spacing: 26

        // SYSTEM (100% real /proc, /sys, QStorageInfo)
        ColumnLayout {
            Layout.fillWidth: true
            visible: luna.showSystemWidget
            spacing: 9

            Text {
                text: "SYSTEM"
                color: Theme.withAlpha(Theme.accentHero, 0.78)
                font.family: Theme.monoFont
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1.6
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.withAlpha(Theme.accentHero, 0.22) }

            Repeater {
                model: [
                    { label: "CPU", value: sysStats.cpuPercent + "%", ratio: sysStats.cpuPercent / 100.0 },
                    { label: "RAM", value: sysStats.ramText, ratio: sysStats.ramRatio },
                    { label: "DISK", value: sysStats.diskText, ratio: sysStats.diskPercent / 100.0 },
                    { label: "TEMP", value: sysStats.tempText, ratio: sysStats.tempRatio }
                ]
                delegate: RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text {
                        Layout.preferredWidth: 38
                        text: modelData.label
                        color: Theme.textMuted
                        font.family: Theme.monoFont
                        font.pixelSize: 10
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 3
                        radius: 2
                        color: Theme.withAlpha("#FFFFFF", 0.16)
                        Rectangle {
                            height: parent.height
                            width: Math.max(0, Math.min(parent.width, parent.width * modelData.ratio))
                            radius: 2
                            color: modelData.label === "TEMP" && modelData.ratio > 0.78 ? Theme.warn : Theme.accentHero
                            Behavior on width { NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutCubic } }
                        }
                    }
                    Text {
                        Layout.preferredWidth: 68
                        horizontalAlignment: Text.AlignRight
                        text: modelData.value
                        color: Theme.text
                        font.family: Theme.monoFont
                        font.pixelSize: 10
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Net: " + sysStats.netStatus; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 10 }
                Item { Layout.fillWidth: true }
                Text { text: "Up " + sysStats.uptimeText; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 10 }
            }
        }

        // PALETTE & CUSTOMIZE (one-click mineral glass theme selector!)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 9

            Text {
                text: "GLASS PALETTE"
                color: Theme.withAlpha(Theme.accentHero, 0.78)
                font.family: Theme.monoFont
                font.pixelSize: 11
                font.weight: Font.Bold
                font.letterSpacing: 1.6
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.withAlpha(Theme.accentHero, 0.22) }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: Theme.palettes
                    delegate: Rectangle {
                        width: 24; height: 24; radius: 12
                        color: modelData.primary
                        border.color: luna.accentIndex === index ? "#FFFFFF" : Theme.withAlpha(modelData.hero, 0.4)
                        border.width: luna.accentIndex === index ? 2.5 : 1
                        scale: luna.accentIndex === index ? 1.12 : 1.0
                        Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack } }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: luna.accentIndex = index }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: Theme.p.name
                    color: Theme.accentHero
                    font.family: Theme.monoFont
                    font.pixelSize: 11
                }
            }

            // Quiet quick-action pills
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    height: 28; radius: 14
                    width: searchHint.implicitWidth + 24
                    color: Theme.withAlpha(Theme.desktopBg, 0.42)
                    border.color: Theme.accentBorder; border.width: 1
                    Text { id: searchHint; anchors.centerIn: parent; text: "Search  Ctrl+Space"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 11 }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.openSpotlight() }
                }

                Rectangle {
                    height: 28; radius: 14
                    width: custHint.implicitWidth + 22
                    color: Theme.withAlpha(Theme.desktopBg, 0.42)
                    border.color: Theme.border; border.width: 1
                    Text { id: custHint; anchors.centerIn: parent; text: "Customize"; color: Theme.textMuted; font.family: Theme.uiFont; font.pixelSize: 11 }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.launchApp("settings") }
                }
            }
        }
    }
}
