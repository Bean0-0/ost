// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import "../qml" as Ost

// The shared parts of Outlook's event page by keyboard (TASK-0857.02):
// the switch, the field, tool and bar buttons. Each is a Tab stop while it
// can act; Enter, Return or Space acts once; off, it does nothing, and
// one turned off while it has the focus is no stop once the focus moves
// on. Offscreen (tools/ci/qml-tests.sh).
Item {
    id: root
    width: 600
    height: 200

    Ost.Theme { id: theme }

    Row {
        spacing: 8
        Item { id: before; width: 10; height: 10; activeFocusOnTab: true }
        Ost.MeetingForm.OutlookSwitch { id: sw; accessible: "Switch"; onToggled: on = !on }
        Ost.MeetingForm.OutlookFieldButton { id: field; icon: "add-20"; label: "Field" }
        Ost.MeetingForm.OutlookToolButton { id: tool; icon: "add-20"; tip: "Tool" }
        Ost.MeetingForm.OutlookBarButton { id: bar; icon: "add-20"; label: "Bar" }
        Item { id: after; width: 10; height: 10; activeFocusOnTab: true }
    }

    SignalSpy { id: spy }

    TestCase {
        name: "OutlookPageParts"
        when: windowShown

        function init() {
            sw.enabledState = true
            bar.enabledState = true
            sw.on = false
        }

        function test_tab_reaches_each_in_order() {
            before.forceActiveFocus(Qt.TabFocusReason)
            const order = []
            for (let i = 0; i < 5; i++) {
                keyClick(Qt.Key_Tab)
                order.push(root.Window.activeFocusItem)
            }
            compare(order, [sw, field, tool, bar, after])
        }

        function test_keys_act_once_data() {
            return [
                { tag: "switch", item: sw, signal: "toggled" },
                { tag: "field button", item: field, signal: "clicked" },
                { tag: "tool button", item: tool, signal: "clicked" },
                { tag: "bar button", item: bar, signal: "clicked" }
            ]
        }

        function test_keys_act_once(data) {
            spy.clear()
            spy.target = data.item
            spy.signalName = data.signal
            data.item.forceActiveFocus(Qt.TabFocusReason)
            for (const key of [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space]) {
                const was = spy.count
                keyClick(key)
                compare(spy.count, was + 1, data.tag + ": once by " + key)
            }
            spy.target = null
        }

        function test_off_with_the_focus_data() {
            return [ { tag: "switch", item: sw, signal: "toggled" }, { tag: "bar button", item: bar, signal: "clicked" } ]
        }

        // Turned off while it has the focus: Enter and Space do nothing,
        // and once Tab leaves it, it's no stop.
        function test_off_with_the_focus(data) {
            data.item.forceActiveFocus(Qt.TabFocusReason)
            data.item.enabledState = false
            spy.clear()
            spy.target = data.item
            spy.signalName = data.signal
            keyClick(Qt.Key_Return)
            keyClick(Qt.Key_Space)
            compare(spy.count, 0, data.tag + ": off, the keys do nothing")
            spy.target = null
            keyClick(Qt.Key_Tab)
            verify(!data.item.activeFocus, "Tab moved on")
            compare(data.item.activeFocusOnTab, false, data.tag + ": no stop once the focus left")
        }
    }
}
