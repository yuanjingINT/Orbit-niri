//@ pragma UseQApplication
// niri 桌面：MD3 大时钟（桌面）、灵动岛式状态栏、剪贴板面板
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.SystemTray

ShellRoot {
    id: root

    // ---- 状态栏数据 ----
    property int volume: 0
    property bool muted: false
    property string battery: ""
    property string batteryState: ""
    property string netLabel: ""
    property string winTitle: ""
    property date barNow: new Date()
    property bool barVisible: false  // 状态栏已换成 waybar，quickshell 自带 bar 默认隐藏
    property int trayCount: 0
    property var firstBar: null
    property var menuTarget: null
    property var menuBar: null
    property real menuX: 0
    property real menuY: 0

    QsMenuAnchor {
        id: trayMenu
        menu: root.menuTarget ? root.menuTarget.menu : null
        anchor.window: root.menuBar
        anchor.edges: Edges.Top
        anchor.gravity: Edges.Bottom
        anchor.rect: Qt.rect(root.menuX, root.menuY, 1, 1)
    }

    property color pillBg: Qt.rgba(29 / 255, 27 / 255, 32 / 255, 0.72)
    property color pillBorder: Qt.rgba(208 / 255, 188 / 255, 255 / 255, 0.16)
    property color ink: "#E6E1E5"
    property color inkMuted: "#CAC4D0"

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.barNow = new Date()
    }

    Process {
        id: statusProc
        command: ["/bin/sh", "-c", "$HOME/.local/bin/bar-status.sh"]
        stdout: StdioCollector {
            onDataChanged: {
                var L = text.split("\n")
                root.volume = parseInt(L[0] || "0")
                root.muted = (L[1] || "0") === "1"
                root.battery = (L[2] || "").trim()
                root.batteryState = (L[3] || "").trim()
                root.netLabel = (L[4] || "").trim()
                root.winTitle = (L[5] || "").trim()
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: statusProc.running = true
    }

    // ---- 胶囊组件（灵动岛式）----
    component Pill: Rectangle {
        color: root.pillBg
        border.width: 1
        border.color: root.pillBorder
        radius: height / 2
        height: 28
        implicitWidth: inner.implicitWidth + 24
        default property alias content: inner.data
        Row {
            id: inner
            anchors.centerIn: parent
            spacing: 6
        }
    }

    // ---- 桌面大时钟 ----
    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: clockWin
            required property var modelData
            screen: modelData
            anchors.top: true
            anchors.left: true
            margins.top: Math.round(modelData.height * 0.15)
            margins.left: Math.round((modelData.width - width) / 2)
            implicitWidth: bigClock.implicitWidth
            implicitHeight: bigClock.implicitHeight
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "qs-widgets"

            Text {
                id: bigClock
                text: Qt.formatDateTime(root.barNow, "HH:mm:ss")
                color: root.ink
                font.family: "Noto Sans CJK SC"
                font.pixelSize: 168
                font.weight: Font.Light
                font.letterSpacing: -4
                renderType: Text.NativeRendering
            }
        }
    }

    // ---- 灵动岛式状态栏 ----
    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: bar
            required property var modelData
            screen: modelData
            visible: root.barVisible
            anchors.top: true
            anchors.left: true
            anchors.right: true
            margins.top: 4
            margins.left: 8
            margins.right: 8
            implicitHeight: 36
            color: "transparent"
            exclusionMode: ExclusionMode.Auto
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "qs-bar"
            Component.onCompleted: root.firstBar = bar

            // 左：音量 / 网络 / 电池，各一个独立胶囊
            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Pill {
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        color: root.muted ? "#938F99" : root.ink
                        text: (root.muted ? "󰝟" : (root.volume > 60 ? "󰕾" : (root.volume > 25 ? "󰖀" : "󰕿")))
                            + "  " + root.volume + "%"
                    }
                }

                Pill {
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 12
                        color: root.inkMuted
                        text: "󰤨  " + root.netLabel
                    }
                }

                Pill {
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 13
                        color: root.ink
                        text: (root.batteryState === "Charging" ? "󰂄" : "󰁹") + "  " + root.battery + "%"
                    }
                }
            }

            // 中：时钟胶囊
            Pill {
                anchors.centerIn: parent
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.ink
                    font.family: "Noto Sans CJK SC"
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    text: Qt.formatDateTime(root.barNow, "HH:mm")
                }
            }

            // 右：应用标题 + 系统托盘
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Pill {
                    visible: root.winTitle !== ""
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, bar.width * 0.22)
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignRight
                        color: root.inkMuted
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 12
                        text: root.winTitle
                    }
                }

                Pill {
                    visible: trayRepeater.count > 0
                    Row {
                        id: trayRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Repeater {
                            id: trayRepeater
                            model: SystemTray.items
                            onCountChanged: root.trayCount = count
                            delegate: Item {
                                required property var modelData
                                width: 16
                                height: 16
                                IconImage {
                                    anchors.fill: parent
                                    source: modelData.icon
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: (m) => {
                                        console.log("tray click: button=" + m.button + " hasMenu=" + modelData.hasMenu + " onlyMenu=" + modelData.onlyMenu)
                                        if (m.button === Qt.LeftButton && !(modelData.onlyMenu && modelData.hasMenu)) {
                                            modelData.activate()
                                            return
                                        }
                                        if (!modelData.hasMenu) return
                                        var pt = mapToItem(bar.contentItem, m.x, m.y)
                                        root.menuTarget = modelData
                                        root.menuBar = bar
                                        root.menuX = Math.round(pt.x)
                                        root.menuY = Math.round(pt.y)
                                        trayMenu.open()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- 剪贴板面板 ----
    PanelWindow {
        id: clipPanel
        visible: false
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-clipboard"
        WlrLayershell.keyboardFocus: clipPanel.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        property var entries: []
        property string query: ""
        property string targetName: ""
        screen: {
            for (var i = 0; i < Quickshell.screens.length; i++)
                if (Quickshell.screens[i].name === targetName) return Quickshell.screens[i]
            return Quickshell.screens[0]
        }

        function open() {
            entries = []
            query = ""
            focused.running = true
            visible = true
            lister.running = true
            search.forceActiveFocus()
        }

        function copy(id) {
            copier.command = ["/bin/sh", "-c", "$HOME/.local/bin/clip-copy-id.sh \"" + id + "\""]
            copier.running = true
            visible = false
        }

        property var filtered: {
            var q = query.toLowerCase()
            if (q === "") return entries
            var out = []
            for (var i = 0; i < entries.length; i++) {
                var e = entries[i]
                if ((e.text || "").toLowerCase().indexOf(q) >= 0) out.push(e)
            }
            return out
        }

        Process {
            id: lister
            command: ["sh", "-c", "cliphist list | head -100"]
            stdout: StdioCollector {
                onDataChanged: {
                    var lines = text.split("\n")
                    var out = []
                    for (var i = 0; i < lines.length; i++) {
                        var ln = lines[i]
                        if (!ln) continue
                        var idx = ln.indexOf("\t")
                        if (idx <= 0) continue
                        out.push({
                            id: ln.substring(0, idx),
                            text: ln.substring(idx + 1),
                            isImage: ln.substring(idx + 1).indexOf("[[ binary data") >= 0
                        })
                    }
                    clipPanel.entries = out
                }
            }
        }

        Process { id: copier }

        Process {
            id: focused
            command: ["niri", "msg", "focused-output"]
            stdout: StdioCollector {
                onDataChanged: {
                    var m = text.match(/Output "([^"]+)"/)
                    if (m) clipPanel.targetName = m[1]
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#00000099"
            MouseArea { anchors.fill: parent; onClicked: clipPanel.visible = false }
        }

        Rectangle {
            id: card
            width: Math.min(760, parent.width * 0.55)
            height: Math.min(560, parent.height * 0.72)
            anchors.centerIn: parent
            radius: 28
            color: Qt.rgba(29 / 255, 27 / 255, 32 / 255, 0.97)
            border.width: 1
            border.color: Qt.rgba(208 / 255, 188 / 255, 255 / 255, 0.25)
            MouseArea { anchors.fill: parent }

            Column {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12

                Row {
                    spacing: 12
                    Text {
                        text: "剪贴板"
                        color: root.ink
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 22
                        font.weight: Font.Medium
                    }
                    Text {
                        text: clipPanel.filtered.length + " 条"
                        color: root.inkMuted
                        font.pixelSize: 14
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 44
                    radius: 14
                    color: Qt.rgba(74 / 255, 68 / 255, 88 / 255, 0.6)
                    TextInput {
                        id: search
                        anchors.fill: parent
                        anchors.margins: 12
                        color: root.ink
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 16
                        clip: true
                        onTextEdited: clipPanel.query = text
                        Keys.onEscapePressed: clipPanel.visible = false
                        Keys.onDownPressed: list.incrementCurrentIndex()
                        Keys.onUpPressed: list.decrementCurrentIndex()
                        Keys.onReturnPressed: {
                            var e = clipPanel.filtered[list.currentIndex]
                            if (e) clipPanel.copy(e.id)
                        }
                    }
                    Text {
                        visible: search.text === ""
                        text: "搜索剪贴板…"
                        color: "#938F99"
                        font.pixelSize: 16
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                    }
                }

                ListView {
                    id: list
                    width: parent.width
                    height: parent.height - 90
                    clip: true
                    spacing: 4
                    model: clipPanel.filtered
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: list.width
                        height: 56
                        radius: 12
                        color: (mouse.containsMouse || index === list.currentIndex)
                            ? Qt.rgba(208 / 255, 188 / 255, 255 / 255, 0.12)
                            : "transparent"

                        Text {
                            anchors.fill: parent
                            anchors.margins: 10
                            text: modelData.isImage
                                ? "🖼  " + modelData.text.replace(/\[\[|\]\]/g, "")
                                : modelData.text
                            color: root.ink
                            font.family: "Noto Sans CJK SC"
                            font.pixelSize: 15
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                        }

                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: clipPanel.copy(modelData.id)
                        }
                    }
                }
            }
        }
    }

    // ---- 电源菜单（单面板，长按 Enter/鼠标 3 秒执行）----
    PanelWindow {
        id: powerPanel
        visible: false
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-power"
        WlrLayershell.keyboardFocus: powerPanel.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        property var items: [
            { id: "poweroff",  label: "关机" },
            { id: "reboot",    label: "重启" },
            { id: "screenoff", label: "熄屏" },
            { id: "lock",      label: "锁屏" },
            { id: "lockoff",   label: "锁屏并熄屏" },
            { id: "logout",    label: "退出登录" }
        ]
        property int current: 0
        property real progress: 0

        function open() {
            current = 0
            progress = 0
            visible = true
            keys.forceActiveFocus()
        }
        function cancel() {
            holdTimer.stop()
            progress = 0
            visible = false
        }
        function trigger() {
            var it = items[current]
            holdTimer.stop()
            visible = false
            progress = 0
            runner.command = ["/bin/sh", "-c", "$HOME/.local/bin/power-run.sh \"" + it.id + "\""]
            runner.running = true
        }
        function startHold() { progress = 0; holdTimer.start() }
        function stopHold() { holdTimer.stop(); progress = 0 }

        Timer {
            id: holdTimer
            interval: 50
            repeat: true
            onTriggered: {
                powerPanel.progress += 50 / 3000
                if (powerPanel.progress >= 1) powerPanel.trigger()
            }
        }

        Process { id: runner }

        Item {
            id: keys
            anchors.fill: parent
            focus: true

            Keys.onPressed: (e) => {
                if (e.key === Qt.Key_Escape) {
                    powerPanel.cancel()
                    e.accepted = true
                } else if (e.key === Qt.Key_Down) {
                    powerPanel.current = Math.min(powerPanel.items.length - 1, powerPanel.current + 1)
                    e.accepted = true
                } else if (e.key === Qt.Key_Up) {
                    powerPanel.current = Math.max(0, powerPanel.current - 1)
                    e.accepted = true
                } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !e.isAutoRepeat) {
                    powerPanel.startHold()
                    e.accepted = true
                }
            }
            Keys.onReleased: (e) => {
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                    powerPanel.stopHold()
                    e.accepted = true
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#000000aa"

            Rectangle {
                anchors.centerIn: parent
                width: 400
                height: 388
                radius: 28
                color: Qt.rgba(29 / 255, 27 / 255, 32 / 255, 0.97)
                border.width: 1
                border.color: Qt.rgba(255 / 255, 112 / 255, 67 / 255, 0.30)

                Column {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 6

                    Text {
                        text: "电源"
                        color: root.ink
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 20
                        font.weight: Font.Medium
                        topPadding: 4
                        bottomPadding: 6
                    }

                    Repeater {
                        model: powerPanel.items
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            width: parent.width
                            height: 44
                            radius: 14
                            color: index === powerPanel.current
                                ? Qt.rgba(255 / 255, 112 / 255, 67 / 255, 0.18)
                                : (hover.containsMouse ? Qt.rgba(208 / 255, 188 / 255, 255 / 255, 0.10) : "transparent")

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                color: index === powerPanel.current ? "#ffb599" : root.ink
                                font.family: "Noto Sans CJK SC"
                                font.pixelSize: 16
                            }

                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                onPressed: {
                                    powerPanel.current = index
                                    powerPanel.startHold()
                                }
                                onReleased: powerPanel.stopHold()
                                onCanceled: powerPanel.stopHold()
                            }
                        }
                    }

                    Item { width: 1; height: 6 }

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Qt.rgba(74 / 255, 68 / 255, 88 / 255, 0.6)

                        Rectangle {
                            width: parent.width * Math.min(powerPanel.progress, 1)
                            height: parent.height
                            radius: 3
                            color: "#ff7043"
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: powerPanel.progress > 0 ? "按住不放，3 秒后执行" : "↑↓ 选择，按住 Enter 或鼠标 3 秒执行，Esc 取消"
                        color: root.inkMuted
                        font.family: "Noto Sans CJK SC"
                        font.pixelSize: 12
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "power"
        function open(): void { powerPanel.open() }
        function cancel(): void { powerPanel.cancel() }
    }

    IpcHandler {
        target: "bar"
        function toggle(): void { root.barVisible = !root.barVisible }
        function show(): void { root.barVisible = true }
        function hide(): void { root.barVisible = false }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            if (clipPanel.visible) clipPanel.visible = false
            else clipPanel.open()
        }
        function close(): void { clipPanel.visible = false }
    }

    IpcHandler {
        target: "debug"
        function status(): string {
            return "vol=" + root.volume + " muted=" + root.muted + " bat=" + root.battery
                 + " net=" + root.netLabel + " title=[" + root.winTitle + "]"
                 + " tray=" + root.trayCount
        }
        function menu(index: int): string {
            if (SystemTray.items.length === 0) return "no tray items"
            var list = SystemTray.items.values ? SystemTray.items.values : SystemTray.items
            var it = list[index]
            if (!it) return "no such item"
            if (!root.firstBar) return "no bar window"
            if (!it.hasMenu) return "item " + it.id + " has no menu"
            root.menuTarget = it
            root.menuBar = root.firstBar
            root.menuX = 400
            root.menuY = 40
            trayMenu.open()
            return "opened menu for " + it.id
        }
        function closemenu(): void { trayMenu.close() }
        function menuvisible(): bool { return trayMenu.visible }
    }
}
