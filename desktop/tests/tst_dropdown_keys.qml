// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtQuick.Controls
import "../qml" as Ost

// Dropdown.qml by keyboard (TASK-0857), in a dialog with its own Escape
// shortcut, as Meeting options has: the list opens on the option shown, its
// keys are Fluent's Dropdown's, and Esc closes the list alone.
Item {
    id: root
    width: 500
    height: 500

    Ost.Theme { id: theme }

    component Stop: Rectangle {
        width: 60; height: 20
        activeFocusOnTab: true
        Rectangle { visible: parent.activeFocus; anchors.fill: parent; color: "transparent"; border.width: 2 }
        Accessible.role: Accessible.Button
        Accessible.name: objectName
    }
    property var picks: []
    property int escapes: 0
    property string shown: "Beta"
    property var options: []

    Popup {
        id: dialog
        parent: Overlay.overlay
        modal: true; focus: true
        width: 400; height: 460
        closePolicy: Popup.NoAutoClose
        Shortcut { sequence: "Escape"; enabled: dialog.opened; onActivated: root.escapes++ }
        Stop { id: before; objectName: "before" }
        Ost.Dropdown {
            id: dd
            y: 40; width: 200
            accessibleName: "Letter"
            label: root.shown
            options: root.options
            onPicked: v => { root.picks.push(v); root.shown = options.find(o => o[0] === v)[1] }
        }
        Stop { y: 90; objectName: "after" }
    }

    KeyTestCase {
        id: walk
        name: "DropdownKeys"
        scene: dialog.contentItem

        function init() {
            guard()
            root.options = [["a", "Alpha"], ["b", "Beta"], ["g", "Gamma"], ["gr", "Green"]]
            root.shown = "Beta"
            root.picks = []
            root.escapes = 0
            dd.enabled = true
            dialog.open()
            tryCompare(dialog, "opened", true)
            before.forceActiveFocus(Qt.TabFocusReason)
        }
        function cleanup() {
            guarded()
            if (rows().length) keyClick(Qt.Key_Escape)
            dialog.close()
            tryCompare(dialog, "visible", false)
        }
        /// The rows shown, wherever the list is.
        function rows() {
            const out = []
            const go = it => {
                if (!it || !it.visible) return
                if (it.Accessible.role === Accessible.ListItem) out.push(it)
                for (const c of it.children) go(c)
            }
            go(root.Overlay.overlay)
            return out
        }
        function open(key) { on("Letter"); keyClick(key); tryVerify(() => rows().length === root.options.length, 1000, "the list opens") }
        function shut(why) { tryVerify(() => rows().length === 0, 1000, (why || "") + " the list is closed"); on("Letter", why) }

        function test_one_stop_between_its_neighbours() {
            tabs(["Letter", "after"])
            keyClick(Qt.Key_Backtab)
            on("Letter")
            keyClick(Qt.Key_Backtab)
            on("before")
            compare(rows().length, 0, "the focus alone opens nothing")
            compare(dd.Accessible.description, "Beta", "the value is said")
        }
        function test_the_list_opens_on_the_option_shown_data() {
            return [{ tag: "Enter", key: Qt.Key_Enter }, { tag: "Return", key: Qt.Key_Return }, { tag: "Space", key: Qt.Key_Space },
                    { tag: "Down", key: Qt.Key_Down }, { tag: "Up", key: Qt.Key_Up }]
        }
        function test_the_list_opens_on_the_option_shown(d) {
            tabs(["Letter"])
            open(d.key)
            on("Beta")
            verify(focused().Accessible.selected, "marked as the one chosen")
            compare(root.picks, [])
        }
        function test_the_arrows_stop_at_the_ends_and_pick_nothing() {
            tabs(["Letter"])
            open(Qt.Key_Down)
            for (const s of [[Qt.Key_Down, "Gamma"], [Qt.Key_Down, "Green"], [Qt.Key_Down, "Green"], [Qt.Key_Home, "Alpha"], [Qt.Key_Up, "Alpha"], [Qt.Key_End, "Green"]]) {
                keyClick(s[0])
                on(s[1])
            }
            compare(root.picks, [])
        }
        function test_enter_and_space_pick_once_and_go_back_data() {
            return [{ tag: "Enter", key: Qt.Key_Enter }, { tag: "Return", key: Qt.Key_Return }, { tag: "Space", key: Qt.Key_Space }]
        }
        function test_enter_and_space_pick_once_and_go_back(d) {
            tabs(["Letter"])
            open(Qt.Key_Down)
            keyClick(Qt.Key_Down)
            on("Gamma")
            keyClick(d.key)
            shut("picked:")
            compare(root.picks, ["g"])
            compare(root.shown, "Gamma")
        }
        // (keyPress again and again is no repeat in Qt's test; the event is.)
        function test_a_held_key_opens_the_list_and_picks_nothing() {
            tabs(["Letter"])
            const held = { key: Qt.Key_Return, modifiers: 0, text: "\r", isAutoRepeat: true, accepted: false }
            dd.key(held, "")
            verify(held.accepted)
            compare(rows().length, 0, "a repeat opens nothing")
            open(Qt.Key_Return)
            const again = { key: Qt.Key_Return, modifiers: 0, text: "\r", isAutoRepeat: true, accepted: false }
            let view = focused()
            while (typeof view.key !== "function") view = view.parent
            view.key(again)
            verify(again.accepted)
            compare(root.picks, [])
            compare(rows().length, 4, "still open")
        }
        function test_escape_closes_the_list_alone() {
            tabs(["Letter"])
            open(Qt.Key_Down)
            keyClick(Qt.Key_Down)
            on("Gamma")
            keyClick(Qt.Key_Escape)
            shut("Esc:")
            compare(root.picks, [])
            compare(root.escapes, 0, "the dialog's Escape wasn't asked")
            verify(dialog.opened)
            keyClick(Qt.Key_Escape)
            compare(root.escapes, 1, "the next one is the dialog's")
        }
        // With no option shown the keyboard is on no row yet.
        function test_escape_and_the_arrows_with_no_option_chosen() {
            root.shown = "Select one"
            tabs(["Letter"])
            open(Qt.Key_Down)
            keyClick(Qt.Key_Escape)
            shut("Esc:")
            compare(root.escapes, 0)
            open(Qt.Key_Down)
            keyClick(Qt.Key_Down)
            on("Alpha")
        }
        function test_tab_picks_what_was_moved_to_and_goes_on() {
            tabs(["Letter"])
            open(Qt.Key_Down)
            keyClick(Qt.Key_Tab)
            on("after")
            compare(rows().length, 0)
            compare(root.picks, [], "nothing moved to: nothing picked")
            keyClick(Qt.Key_Backtab)
            open(Qt.Key_Down)
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Backtab)
            on("before")
            compare(rows().length, 0)
            compare(root.picks, ["g"])
        }
        function test_letters_go_to_the_option_they_begin() {
            tabs(["Letter"])
            open(Qt.Key_G)
            on("Gamma")
            keyClick(Qt.Key_R)
            on("Green")
            wait(600)
            keyClick(Qt.Key_G)
            on("Gamma", "a pause starts over")
            compare(root.picks, [])
        }
        function test_the_pointer_opens_it_as_before_and_the_keys_go_on_from_there() {
            mouseClick(dd)
            tryVerify(() => rows().length === 4)
            tryVerify(() => focusName() === "Beta", 1000, "the keyboard is in the list")
            verify(!outline(focused()).visible, "no outline before a key")
            compare(String(focused().color), String(Qt.color("transparent")))
            keyClick(Qt.Key_Down)
            on("Gamma")
            mouseClick(rows()[0])
            tryVerify(() => rows().length === 0)
            compare(root.picks, ["a"])
        }
        function test_a_long_list_scrolls_to_the_keyboard() {
            root.options = Array.from({ length: 40 }, (_, i) => ["v" + i, "Option " + i])
            root.shown = "Option 30"
            tabs(["Letter"])
            open(Qt.Key_Down)
            on("Option 30")
            const view = focused().parent.parent.parent
            const inView = () => { const y = focused().mapToItem(view, 0, 0).y; return y >= 0 && y + focused().height <= view.height }
            verify(inView(), "the option shown is in view")
            keyClick(Qt.Key_Home)
            on("Option 0")
            verify(inView())
            keyClick(Qt.Key_PageDown)
            on("Option 10")
            verify(inView())
        }
        function test_options_that_come_in_keep_the_keyboard() {
            tabs(["Letter"])
            open(Qt.Key_Down)
            root.options = root.options.concat([["z", "Zeta"]])
            tryVerify(() => rows().length === 5)
            on("Beta")
            keyClick(Qt.Key_End)
            on("Zeta")
        }
        function test_off_it_is_no_stop() {
            dd.enabled = false
            tabs(["after"])
        }
    }
}
