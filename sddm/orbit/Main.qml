import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: root
    color: "#000000"
    property bool busy: false
    property date now: new Date()
    property string note: ""
    property real sweep: 0
    readonly property string face: "Noto Sans CJK SC"
    Timer {
        running: true
        repeat: true
        interval: Math.max(500, 60000 - root.now.getSeconds() * 1000 - root.now.getMilliseconds())
        onTriggered: root.now = new Date()
    }
    function login() {
        if (busy || session.currentIndex < 0) return
        if (!account.text.trim()) {
            account.forceActiveFocus()
            return
        }
        note = ""
        busy = true
        sddm.login(account.text.trim(), password.text, session.currentIndex)
    }
    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            password.clear()
            root.note = "登录失败，请检查用户名和密码"
            password.forceActiveFocus()
        }
        function onLoginSucceeded() { password.clear() }
    }
    component Entry: TextField {
        width: parent.width
        height: 48
        color: "#fafafa"
        placeholderTextColor: "#949494"
        font.family: root.face
        font.pixelSize: 16
        leftPadding: 16
        readOnly: root.busy
        selectByMouse: true
        background: Rectangle {
            radius: 12
            color: "#101010"
            border.color: parent.activeFocus ? "#cdcdcd" : "#303030"
        }
    }
    component Action: Button {
        font.family: root.face
        font.pixelSize: 14
        height: 38
        horizontalPadding: 16
        background: Rectangle {
            color: parent.down ? "#343434" : parent.hovered || parent.visualFocus ? "#202020" : "transparent"
            radius: 10
        }
        contentItem: Text {
            text: parent.text
            font: parent.font
            color: "#dddddd"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
    Column {
        id: form
        width: Math.min(328, root.width - 48)
        anchors.centerIn: parent
        spacing: 0
        Item {
            id: emblem
            anchors.horizontalCenter: parent.horizontalCenter
            width: 54
            height: 54
            Image {
                id: planet
                anchors.fill: parent
                source: "planet.svg"
                sourceSize: Qt.size(108,108)
            }
            Item {
                anchors.fill: parent
                rotation: -29
                visible: root.sweep > 0 && root.sweep < 1
                Repeater {
                    model: 12
                    Rectangle {
                        required property int index
                        readonly property real t: Math.max(0, Math.min(1, root.sweep * 1.16 - index * 0.014))
                        readonly property real angle: (1.18 - t * 2.18) * Math.PI
                        width: 4.2 - index * 0.27
                        height: width
                        radius: width / 2
                        x: 27 + Math.cos(angle) * (54 - 22*t) - radius
                        y: 27 + Math.sin(angle) * (19 - 7*t) - radius
                        color: "#ffffff"
                        opacity: (1 - index / 12) * Math.min(1, t * 8, (1-t) * 8)
                    }
                }
            }
        }
        Item { width: 1; height: 12 }
        Text {
            id: timeText
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "HH:mm")
            color: "white"
            font.family: "Adwaita Sans"
            font.weight: Font.DemiBold
            font.pixelSize: 74
            font.letterSpacing: -2
            transform: Translate { id: rise }
        }
        Text {
            id: dateText
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.now.toLocaleDateString(Qt.locale("zh_CN"), "M月d日   dddd")
            color: "#bcbcbc"
            font.family: root.face
            font.pixelSize: 16
        }
        Item { width: 1; height: 36 }
        Entry {
            id: account
            text: userModel.lastUser || ""
            placeholderText: "用户名"
            onAccepted: password.forceActiveFocus()
        }
        Item { width: 1; height: 12 }
        Item {
            width: parent.width
            height: 48
            Entry {
                id: password
                placeholderText: "密码"
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                rightPadding: 54
                onAccepted: root.login()
                onTextEdited: root.note = ""
                Keys.onEscapePressed: clear()
            }
            Button {
                width: 34
                height: 34
                anchors.right: parent.right
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                enabled: !root.busy
                Accessible.name: "登录"
                onClicked: root.login()
                background: Rectangle {
                    radius: 9
                    color: parent.down ? "#bdbdbd" : parent.hovered || parent.visualFocus ? "#e0e0e0" : "#ffffff"
                }
                contentItem: Text {
                    text: "→"
                    color: "#000"
                    font.family: "DejaVu Sans"
                    font.pixelSize: 21
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
        Text {
            height: 42
            anchors.horizontalCenter: parent.horizontalCenter
            verticalAlignment: Text.AlignVCenter
            text: root.busy ? "正在登录…" : root.note || (keyboard.capsLock ? "大写锁定已开启" : "")
            color: root.note ? "#ff9c92" : "#c0c0c0"
            font.family: root.face
            font.pixelSize: 14
        }
    }
    ComboBox {
        id: session
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 24
        width: Math.min(230, root.width * 0.42)
        height: 40
        model: sessionModel
        textRole: "name"
        enabled: !root.busy
        font.family: root.face
        font.pixelSize: 14
        palette.buttonText: "#eeeeee"
        palette.button: "#141414"
        palette.window: "#141414"
        palette.base: "#141414"
        palette.text: "#eeeeee"
        palette.windowText: "#eeeeee"
        palette.highlight: "#484848"
        palette.highlightedText: "#ffffff"
        background: Rectangle {
            color: "#111111"
            radius: 10
            border.color: parent.visualFocus ? "#eeeeee" : "#343434"
        }
        Component.onCompleted: {
            const niri = find("Niri", Qt.MatchFixedString)
            currentIndex = niri >= 0 ? niri : Math.max(0, sessionModel.lastIndex)
        }
    }
    Row {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 24
        spacing: 4
        Action { text: "重启"; visible: sddm.canReboot; onClicked: sddm.reboot() }
        Action { text: "关机"; visible: sddm.canPowerOff; onClicked: sddm.powerOff() }
    }
    ParallelAnimation {
        id: intro
        NumberAnimation { target: root; property: "sweep"; from: 0; to: 1; duration: 1100; easing.type: Easing.InOutSine }
        NumberAnimation { target: planet; property: "scale"; from: 0.68; to: 1; duration: 680; easing.type: Easing.OutCubic }
        NumberAnimation { target: planet; property: "rotation"; from: -18; to: 0; duration: 800; easing.type: Easing.OutCubic }
        NumberAnimation { target: planet; property: "opacity"; from: 0; to: 1; duration: 330 }
        NumberAnimation { target: rise; property: "y"; from: 12; to: 0; duration: 720; easing.type: Easing.OutCubic }
        NumberAnimation { target: timeText; property: "opacity"; from: 0; to: 1; duration: 580 }
        NumberAnimation { target: dateText; property: "opacity"; from: 0; to: 1; duration: 850 }
    }
    Component.onCompleted: {
        (account.text ? password : account).forceActiveFocus()
        intro.start()
    }
}
