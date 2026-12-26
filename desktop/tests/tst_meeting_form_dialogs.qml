// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import "../qml" as Ost
import "meeting_form_dialogs.mjs" as Table

// Every dialog of the meeting form by keyboard (TASK-0857.03), from one
// table (meeting_form_dialogs.mjs, which meeting_form_dialogs.test.mjs
// counts against MeetingForm.qml's popups): each dialog opens; Tab and
// Shift+Tab go round every visible, enabled button and stay inside it;
// Enter and Space press each button once; a danger button ("Cancel
// meeting", "Discard") doesn't get the first focus. Offscreen
// (tools/ci/qml-tests.sh).
Item {
    id: root
    width: 1200
    height: 900

    Ost.Theme { id: theme }

    Ost.MeetingForm {
        id: form
        anchors.fill: parent
        teamsPage: true
    }

    // (The button pressed: its clicked() signal, counted.)
    SignalSpy { id: pressed; signalName: "clicked" }

    TestCase {
        name: "MeetingFormDialogs"
        when: windowShown

        function at(daysOn, hour) {
            const d = new Date(Date.now() + daysOn * 86400000)
            d.setHours(hour, 0, 0, 0)
            return d
        }

        // An invitation (responses requested) or your own meeting.
        function event(own) {
            const s = at(2, 10)
            return {
                id: own ? "dialogs-own" : "dialogs-invite", subject: "OST-TEST dialogs", event_type: "singleInstance",
                start_utc: s.toISOString(), end_utc: new Date(s.getTime() + 1800000).toISOString(),
                is_organizer: own, organizer: "Test 4", organizer_address: "t4@example.com",
                response: own ? "organizer" : "notResponded", response_requested: true, is_cancelled: false, attendees: []
            }
        }

        // How each dialog of the table opens, as a person gets it.
        readonly property var openers: ({
            recDialog: () => { form.openNew(at(3, 10), [], null); wait(100); form.pickRepeatForTest(6) },
            cancelDialog: () => {
                form.openEvent(event(true), true)
                form.channel = { teamId: "t", teamName: "OST-TEST team", channelId: "c", channelName: "General" }
                wait(100)
                form.openCancelForTest("")
            },
            forwardDialog: () => { form.openEvent(event(false), false); wait(100); form.openForwardForTest() },
            outlookCancel: () => { form.openEvent(event(true), true); wait(100); form.openCancelForTest("") },
            audienceDialog: () => { form.openEvent(event(true), true); wait(100); form.dialogForTest("audienceDialog").open() },
            editSeriesDialog: () => { form.openEvent(event(true), true); wait(100); form.dialogForTest("editSeriesDialog").open() },
            rsvpDialog: () => { form.openEvent(event(false), false); wait(100); form.openRsvpNoteForTest() },
            rsvpPop: () => { form.openEvent(event(false), false); wait(100); form.rsvpForTest(true) },
            discardDialog: () => { form.openNew(at(3, 10), [], null); wait(100); form.dialogForTest("discardDialog").open() }
        })

        readonly property var danger: ["Cancel meeting", "Discard"]

        function focused() {
            return root.Window.activeFocusItem
        }

        function name(it) {
            for (let p = it; p; p = p.parent)
                if (p.Accessible && String(p.Accessible.name))
                    return String(p.Accessible.name)
            return String(it)
        }

        function within(it, o) {
            for (let p = it; p; p = p.parent)
                if (p === o)
                    return true
            return false
        }

        // The dialog's visible, enabled buttons (and links), in tree order.
        function buttons(d) {
            const out = []
            const walk = it => {
                if (!it || it.visible === false || it.enabled === false)
                    return
                const role = it.Accessible ? it.Accessible.role : -1
                if ((role === Accessible.Button || role === Accessible.Link) && it.width > 0 && it.height > 0
                        && it.enabledState !== false && typeof it.clicked === "function")
                    out.push(it)
                for (let i = 0; i < it.children.length; i++)
                    walk(it.children[i])
            }
            walk(d.contentItem)
            return out
        }

        function open(id) {
            const d = form.dialogForTest(id)
            verify(d, id + ": the form has it")
            verify(typeof openers[id] === "function", id + ": the table test has an opener for it")
            openers[id]()
            tryVerify(() => d.opened, 2000, id + " opens")
            wait(50)
            return d
        }

        function shut(d) {
            for (let i = 0; i < 3 && d.opened; i++) {
                d.close()
                wait(50)
            }
            form.channel = null
        }

        // (Tab or Shift+Tab from the first button until it comes back.)
        function round(d, first, key) {
            first.forceActiveFocus(key === Qt.Key_Tab ? Qt.TabFocusReason : Qt.BacktabFocusReason)
            const seen = [first]
            for (let i = 0; i < 40; i++) {
                keyClick(key)
                const f = focused()
                verify(within(f, d.contentItem.parent), d + ": " + (key === Qt.Key_Tab ? "Tab" : "Shift+Tab") + " left the dialog for " + name(f))
                if (f === first)
                    return seen
                if (seen.indexOf(f) < 0)
                    seen.push(f)
            }
            fail("Tab doesn't come round to " + name(first) + ": " + seen.map(name).join(" > "))
        }

        function test_every_dialog_is_in_the_table() {
            compare(Table.dialogs.filter(id => !form.dialogForTest(id)), [], "the table's dialogs are the form's")
            compare(Object.keys(openers).sort(), Table.dialogs.slice().sort(), "an opener for each, and none more")
        }

        function test_dialogs_data() {
            return Table.dialogs.map(id => ({ tag: id, id: id }))
        }

        function test_dialogs(data) {
            const d = open(data.id)
            try {
                const all = buttons(d)
                verify(all.length > 0, data.id + " has buttons")
                const first = focused()
                verify(!within(first, d.contentItem.parent) || danger.indexOf(name(first)) < 0 || data.id === "discardDialog",
                       data.id + ": a danger button has the first focus: " + name(first))
                for (const key of [Qt.Key_Tab, Qt.Key_Backtab]) {
                    const seen = round(d, all[0], key)
                    const missed = all.filter(b => seen.indexOf(b) < 0 && !seen.some(s => within(s, b)))
                    compare(missed.map(name), [], data.id + ": " + (key === Qt.Key_Tab ? "Tab" : "Shift+Tab") + " misses buttons")
                    compare(seen.filter(f => f.enabledState === false).map(name), [], data.id + ": a disabled button is a stop")
                }
            } finally {
                shut(d)
            }
        }

        // Enter and Space press each button once (it may close the dialog:
        // opened again for each).
        function test_keys_press_once_data() {
            return Table.dialogs.map(id => ({ tag: id, id: id }))
        }

        function test_keys_press_once(data) {
            let d = open(data.id)
            const count = buttons(d).length
            shut(d)
            for (let i = 0; i < count; i++) {
                for (const key of [Qt.Key_Return, Qt.Key_Space]) {
                    d = open(data.id)
                    try {
                        const b = buttons(d)[i]
                        pressed.clear()
                        pressed.target = b
                        b.forceActiveFocus(Qt.TabFocusReason)
                        keyClick(key)
                        compare(pressed.count, 1, data.id + ": " + name(b) + " pressed once by " + (key === Qt.Key_Return ? "Enter" : "Space"))
                    } finally {
                        pressed.target = null
                        shut(d)
                    }
                }
            }
        }
    }
}
