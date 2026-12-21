// Desktop Widgets — Real System Calendar & Clock
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Column {
    id: root
    spacing: 14

    readonly property int todayDay: new Date().getDate()
    readonly property string monthLabel: new Date().toLocaleDateString(Qt.locale("en_US"), "MMMM").toUpperCase()
    readonly property int firstWeekday: {
        const d = new Date()
        return new Date(d.getFullYear(), d.getMonth(), 1).getDay()
    }
    readonly property int daysInMonth: {
        const d = new Date()
        return new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate()
    }

    // Crisp white Calendar widget (uses real system date)
    Rectangle {
        width: 164
        height: 164
        radius: 22
        color: "#F2FFFFFF"
        border.color: "#40FFFFFF"
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 4

            Text {
                text: root.monthLabel
                color: "#FF3B30"
                font.family: Theme.uiFont
                font.pixelSize: 10
                font.weight: Font.Bold
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 7
                rowSpacing: 3
                columnSpacing: 2

                Repeater {
                    model: ["S", "M", "T", "W", "T", "F", "S"]
                    delegate: Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: "#8E8E93"
                        font.family: Theme.uiFont
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                    }
                }

                Repeater {
                    model: 35
                    delegate: Item {
                        readonly property int dayNum: index - root.firstWeekday + 1
                        readonly property bool valid: dayNum >= 1 && dayNum <= root.daysInMonth
                        readonly property bool isToday: valid && dayNum === root.todayDay
                        Layout.fillWidth: true
                        Layout.preferredHeight: 16

                        Rectangle {
                            anchors.centerIn: parent
                            width: 17; height: 17; radius: 9
                            color: "#FF3B30"
                            visible: isToday
                        }
                        Text {
                            anchors.centerIn: parent
                            text: valid ? String(dayNum) : ""
                            color: isToday ? "#FFFFFF" : "#1C1C1E"
                            font.family: Theme.uiFont
                            font.pixelSize: 9
                            font.weight: isToday ? Font.Bold : Font.Medium
                        }
                    }
                }
            }
        }
    }
}
