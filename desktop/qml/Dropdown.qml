pragma ComponentBehavior: Bound
// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtQuick.Controls
import "choice_list.mjs" as ChoiceList
import "key_press.mjs" as KeyPress

// Teams' Fluent dropdown as its dialogs and panes draw it (measured in the
// Record and transcribe dialogs and the Caption styles pane on winpc):
// 30 tall, white with a #D1D1D1 hairline and a NeutralStrokeAccessible
// bottom line, the value at 12 (14/20), a 20 px chevron; its list opens
// below (above when there's no room), 32 px rows, scrolling past 300.
// options: [[value, label]]; `label` is what it shows.
// By keyboard (TASK-0857), as Fluent's Dropdown: one Tab stop; Enter, Space,
// Down or Up open the list on the option shown, a letter on the one it
// begins. In it the arrows, Home, End, Page Up / Down and letters move, Enter
// or Space picks, Tab picks what was moved to and goes on, and Esc closes the
// list alone (not the dialog or pane it is in), the focus back here.
Rectangle {
    id: dd
    /// The window's theme, typed: read it as dd.th.<token> (TASK-0666).
    readonly property Theme th: theme
    property string label
    property var options: []
    property string accessibleName
    signal picked(string code)
    height: 30; radius: 4
    color: dd.th.surface
    border.color: dd.th.stroke; border.width: 0.67
    Rectangle { anchors.bottom: parent.bottom; x: 1; width: parent.width - 2; height: dd.th.tableBorder; color: dd.th.textSecondary }
    Text {
        x: 12; anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 52; elide: Text.ElideRight
        textFormat: Text.PlainText
        text: dd.label
        font.family: dd.th.font; font.pixelSize: 14
        color: dd.th.text
    }
    FluentIcon { x: parent.width - 30; anchors.verticalCenter: parent.verticalCenter; name: "chevron-down-20"; size: 20; color: dd.th.textStrong }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: list.visible ? list.close() : list.open() }
    activeFocusOnTab: true
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space || e.key === Qt.Key_Down || e.key === Qt.Key_Up) dd.key(e, "")
        else if (ChoiceList.letter(e)) dd.key(e, ChoiceList.letter(e))
    }
    /// A key that opens the list (`typed`: by a letter; a held key's
    /// repeats open nothing).
    function key(e, typed) {
        if (e.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) return
        if (typed || KeyPress.acts(e)) dd.openByKey(typed)
        e.accepted = true
    }
    Rectangle {
        visible: dd.activeFocus
        anchors.fill: parent; radius: 4
        color: "transparent"; border.width: 2; border.color: dd.th.focusRing(dd)
    }
    Accessible.role: Accessible.ComboBox
    Accessible.name: dd.accessibleName
    // (What it shows, where the name doesn't say it.)
    Accessible.description: dd.label === dd.accessibleName ? "" : dd.label
    Accessible.onPressAction: dd.openByKey("")
    /// The list, opened by the keyboard (`typed`: at the option it begins).
    function openByKey(typed) {
        if (!dd.options.length) return
        list.keyed = true
        list.typed = ""
        list.open()
        if (typed) list.type(typed)
    }
    Popup {
        id: list
        parent: Overlay.overlay
        // The keyboard is the list's while it's open. (Closing on Escape, it
        // keeps the Escape shortcut of a dialog under it out, too.)
        focus: true
        /// The option the keyboard is on (-1: none), shown once a key was
        /// used: opened by the pointer the list looks as it always did.
        property int at: -1
        property bool keyed: false
        /// The option shown, where the list opens.
        property int start: -1
        /// The letters typed within half a second.
        property string typed: ""
        function land() {
            const row = rows.itemAt(list.at)
            if (row) row.forceActiveFocus(Qt.PopupFocusReason)
        }
        function go(i) {
            if (i < 0) return
            list.keyed = true
            list.at = i
            list.land()
        }
        function type(letter) {
            list.typed += letter
            pause.restart()
            list.go(ChoiceList.typedTo(dd.options.map(o => o[1]), list.at, list.typed))
        }
        /// Closed by a key: the focus back on the dropdown.
        function leave() {
            dd.forceActiveFocus(Qt.PopupFocusReason)
            list.close()
        }
        function pick() {
            const o = dd.options[list.at]
            list.leave()
            if (o) dd.picked(o[0])
        }
        onOpened: list.land()
        onClosed: list.keyed = false
        Timer { id: pause; interval: 500; onTriggered: list.typed = "" }
        // (Options that come in while it's open make the rows anew.)
        Connections {
            target: dd
            enabled: list.opened
            function onOptionsChanged() {
                list.at = Math.min(list.at, dd.options.length - 1)
                Qt.callLater(list.land)
            }
        }
        padding: 4
        width: dd.width + 1.33
        height: Math.min(300, col.implicitHeight + 8)
        background: FluentSurface { depth: 16; radius: 4; color: dd.th.surface }
        // The rows are made the first time the list opens (TASK-0492):
        // closed lists in hidden dialogs held thousands of objects at idle.
        property bool built: false
        onAboutToShow: {
            built = true
            // (The new rows laid out now, so the list's height, and where
            // it opens, count them.)
            col.forceLayout()
            start = dd.options.findIndex(o => o[1] === dd.label)
            at = start
            const p = dd.mapToItem(Overlay.overlay, 0, 0)
            x = p.x - 0.67
            const below = p.y + dd.height + 2.67
            y = below + height <= Overlay.overlay.height ? below : p.y - height - 2.67
        }
        // keyboard-group: the rows, moved through by the view's key()
        Flickable {
            id: view
            anchors.fill: parent
            // (Here with no option chosen yet, or its row made anew.)
            focus: true
            Keys.onPressed: e => view.key(e)
            function key(e) {
                const typed = ChoiceList.letter(e)
                const to = e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier) ? -1 : ChoiceList.move(e.key, list.at, dd.options.length)
                if (to >= 0) list.go(to)
                else if (typed) list.type(typed)
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { if (KeyPress.acts(e)) list.pick() }
                else if (e.key === Qt.Key_Escape) list.leave()
                else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) {
                    if (list.at !== list.start) list.pick(); else list.leave()
                    const next = dd.nextItemInFocusChain(e.key === Qt.Key_Tab)
                    if (next) next.forceActiveFocus(e.key === Qt.Key_Tab ? Qt.TabFocusReason : Qt.BacktabFocusReason)
                } else return
                e.accepted = true
            }
            contentHeight: col.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            Column {
                id: col
                width: parent.width
                Repeater {
                    id: rows
                    model: list.built ? dd.options : []
                    Rectangle {
                        id: opt
                        required property var modelData
                        required property int index
                        readonly property bool here: list.keyed && opt.activeFocus
                        width: col.width; height: 32; radius: 4
                        color: oh.hovered || opt.here ? dd.th.menuHover : "transparent"
                        Text {
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 16; elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: opt.modelData[1]
                            font.family: dd.th.font; font.pixelSize: 14
                            color: dd.th.onFill(opt, dd.th.text)
                        }
                        HoverHandler { id: oh; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { list.close(); dd.picked(opt.modelData[0]) } }
                        Rectangle {
                            visible: opt.here
                            anchors.fill: parent; radius: 4
                            color: "transparent"; border.width: 2; border.color: dd.th.focusRing(opt)
                        }
                        Accessible.role: Accessible.ListItem
                        Accessible.name: opt.modelData[1]
                        Accessible.selectable: true
                        Accessible.selected: opt.index === list.start
                        Accessible.onPressAction: { list.at = opt.index; list.pick() }
                    }
                }
            }
        }
        FocusFollow { view: view }
    }
}
