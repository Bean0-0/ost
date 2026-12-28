// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import "../qml" as Ost

// The event page's dialogs by keyboard, beyond what the dialogs' table test
// presses (tst_meeting_form_dialogs.qml): Email reminder, Upload to's
// folders, and Acceptable times from its button on the page (TASK-0857.03).
// Offscreen (tools/ci/qml-tests.sh).
Item {
    id: root
    width: 1200
    height: 900

    Ost.Theme { id: theme }

    Ost.MeetingForm {
        id: form
        anchors.fill: parent
        teamsPage: false
    }

    // (The dialogs' shared control, on its own.)
    Ost.KeyStop { id: lone; th: theme; label: "Lone"; width: 20; height: 20 }
    SignalSpy { id: loneSpy; target: lone; signalName: "clicked" }

    TestCase {
        name: "OutlookDialogsKeys"
        when: windowShown

        function focused() { return root.Window.activeFocusItem }
        function name() { return focused() ? String(focused().Accessible.name) : "nothing" }
        function press(key, mods) { keyClick(key, mods || Qt.NoModifier); wait(20) }
        function tabTo(what) {
            for (let i = 0; i < 40 && name() !== what; i++) press(Qt.Key_Tab)
            compare(name(), what)
        }
        function day(on) { const d = new Date(); d.setHours(10, 0, 0, 0); d.setDate(d.getDate() + on); return d }

        property var open: null
        function show(id) {
            const s = day(1)
            form.openEvent({
                id: "outlook-dialogs", subject: "OST-TEST dialogs", event_type: "singleInstance",
                start_utc: s.toISOString(), end_utc: new Date(s.getTime() + 1800000).toISOString(),
                is_organizer: true, organizer: "Test 4", organizer_address: "t4@example.com",
                response: "organizer", response_requested: true, is_cancelled: false, attendees: []
            }, true)
            wait(50)
            open = form.dialogForTest(id)
            return open
        }
        function cleanup() {
            for (let i = 0; i < 3 && open && open.opened; i++) { open.close(); wait(50) }
            open = null
            form.copilot = false
        }

        function test_a_stop_turned_off_with_the_focus() {
            lone.enabledState = true
            lone.forceActiveFocus(Qt.TabFocusReason)
            loneSpy.clear()
            for (const key of [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space]) press(key)
            compare(loneSpy.count, 3, "each once")
            lone.enabledState = false
            for (const key of [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space]) press(key)
            mouseClick(lone)
            compare(loneSpy.count, 3, "off: neither key nor click")
            form.forceActiveFocus(Qt.TabFocusReason)
            compare(lone.activeFocusOnTab, false, "no stop once the focus left")
        }

        // ── Email reminder ──────────────────────────────────────────
        function test_add_a_reminder_and_change_it() {
            const d = show("emailReminderDialog")
            d.openFor([])
            tryVerify(() => d.opened)
            tabTo("Add email reminder")
            press(Qt.Key_Return)
            compare(name(), "Remind me: 15 minutes before", "Add: on the time")
            press(Qt.Key_Space)
            tryCompare(root.Window.activeFocusItem.Accessible, "name", "15 minutes before", 1000, "the list, on the picked one")
            press(Qt.Key_Down)
            compare(name(), "30 minutes before")
            press(Qt.Key_Return)
            tryVerify(() => name() === "Remind me: 30 minutes before", 1000, "picked, and back on the box: " + name())
            press(Qt.Key_Tab)
            compare(name(), "Enter a reminder message here (optional)")
            keyClick("h")
            press(Qt.Key_Tab)
            compare(name(), "Save", "Tab leaves the message")
            press(Qt.Key_Return)
            compare(d.list.length, 1)
            compare(d.list[0].offset, 30)
            compare(d.list[0].message, "h", "no tab typed")
            tryVerify(() => name() === "Add email reminder", 1000, "saved: on Add again, now " + name())
            press(Qt.Key_Tab, Qt.ShiftModifier)
            compare(name(), "Remove email reminder")
            press(Qt.Key_Tab, Qt.ShiftModifier)
            compare(name(), "Edit email reminder")
            compare(focused().Accessible.description, "Remind me: 30 minutes before", "which one")
            press(Qt.Key_Return)
            compare(name(), "Remind me: 30 minutes before")
            tabTo("Discard")
            press(Qt.Key_Return)
            tryVerify(() => name() === "Edit email reminder", 1000, "discarded: on the row it was for, now " + name())
        }

        function test_remove_goes_to_the_next_row() {
            const d = show("emailReminderDialog")
            const r = offset => ({ id: "r" + offset, offset: offset, message: "", sendOption: "User" })
            d.openFor([r(5), r(15), r(30)])
            tryVerify(() => d.opened)
            tabTo("Remove email reminder")
            press(Qt.Key_Return)
            compare(d.list.map(x => x.offset), [15, 30])
            tryVerify(() => name() === "Edit email reminder", 1000, "on Edit, never on another Remove (it saves at once), now " + name())
            compare(focused().Accessible.description, "Remind me: 15 minutes before", "the row that took its place")
            for (let i = 0; i < 3; i++) press(Qt.Key_Tab)
            compare(name(), "Remove email reminder")
            compare(focused().Accessible.description, "Remind me: 30 minutes before")
            press(Qt.Key_Return)
            tryVerify(() => name() === "Edit email reminder", 1000)
            compare(focused().Accessible.description, "Remind me: 15 minutes before", "the last one gone: the one before")
            press(Qt.Key_Tab)
            press(Qt.Key_Return)
            compare(d.list.length, 0)
            tryVerify(() => name() === "Add email reminder", 1000, "none left: Add, now " + name())
        }

        // One above the reminder being edited: Save still writes over the one
        // edited. (It wrote over the one after it, which was lost.)
        function test_save_after_removing_one_above() {
            const d = show("emailReminderDialog")
            const r = offset => ({ id: "r" + offset, offset: offset, message: "", sendOption: "User" })
            d.openFor([r(5), r(15), r(30)])
            tryVerify(() => d.opened)
            d.edit(1)
            d.removeRow(0)
            d.saveRow()
            compare(d.list.map(x => x.id + " " + x.offset), ["r15 15", "r30 30"])
        }
        // And the keyboard doesn't land on the edited one's hidden row.
        function test_removing_one_above_the_one_edited() {
            const d = show("emailReminderDialog")
            const r = offset => ({ id: "r" + offset, offset: offset, message: "", sendOption: "User" })
            d.openFor([r(5), r(15), r(30)])
            tryVerify(() => d.opened)
            d.edit(1)
            tabTo("Remove email reminder")
            compare(focused().Accessible.description, "Remind me: 5 minutes before")
            press(Qt.Key_Return)
            tryVerify(() => name() === "Edit email reminder", 1000, "now " + name())
            compare(focused().Accessible.description, "Remind me: 30 minutes before", "the one that shows")
            tabTo("Remove email reminder")
            press(Qt.Key_Return)
            tryVerify(() => name() === "Remind me: 15 minutes before", 1000, "only the edited one left: its first field, now " + name())
        }

        function test_a_custom_date_and_time() {
            const d = show("emailReminderDialog")
            d.eventStart = day(1)
            d.openFor([])
            tryVerify(() => d.opened)
            d.add()
            d.pickCustom()
            tabTo("Select a date")
            const was = new Date(d.customAt)
            press(Qt.Key_Down, Qt.AltModifier)
            tryVerify(() => name() === theme.fmtDate(was, "d, MMMM, yyyy"), 1000, "on the picked day, now " + name())
            press(Qt.Key_Left)
            compare(name(), theme.fmtDate(day(0), "d, MMMM, yyyy"), "Left: the day before")
            press(Qt.Key_Left)
            compare(name(), theme.fmtDate(day(0), "d, MMMM, yyyy"), "a past day can't be reached")
            press(Qt.Key_Return)
            compare(d.customAt.toDateString(), day(0).toDateString())
            tryVerify(() => name() === "Select a date", 1000, "closed, back on the date")
            press(Qt.Key_Tab); press(Qt.Key_Tab)
            compare(name(), "Select a time")
            press(Qt.Key_Space)
            tryVerify(() => name() === theme.fmtTime(was, "h:mm AP"), 1000, "the list on the time, now " + name())
            press(Qt.Key_Down)
            press(Qt.Key_Return)
            compare(d.customAt.getHours() * 60 + d.customAt.getMinutes(), 10 * 60 + 30)
            tryVerify(() => name() === "Select a time", 1000)
        }

        // ── Acceptable times ────────────────────────────────────────

        // From its button on the page and back.
        function test_the_times_open_from_the_page() {
            const d = show("acceptPop")
            form.copilot = true
            wait(20)
            const b = d.parent
            verify(b.visible, "the row shows with Copilot")
            compare(b.Accessible.name, "Acceptable times")
            verify(b.enabledState && b.activeFocusOnTab, "a Tab stop")
            b.forceActiveFocus(Qt.TabFocusReason)
            press(Qt.Key_Return)
            tryVerify(() => d.opened)
            press(Qt.Key_Tab)
            verify(name() !== "nothing" && focused() !== b, "Tab goes into it, on " + name())
            press(Qt.Key_Escape)
            tryVerify(() => focused() === b, 1000, "Esc: back on the button, now " + name())
        }

        // ── Upload to ───────────────────────────────────────────────
        function folders(d, id, names) { d.answer("driveFolders", { folderId: id, folders: names.map(n => ({ id: n, name: "OST-TEST folder " + n })) }, "") }
        function test_folders_by_keyboard() {
            const d = show("uploadTo")
            d.openFor("/nowhere/OST-TEST.txt")
            tryVerify(() => d.opened)
            tabTo("Change location")
            press(Qt.Key_Return)
            verify(d.browsing)
            folders(d, "root", ["A", "B"])
            tryVerify(() => name() === "OST-TEST folder A", 1000, "on the first folder, now " + name())
            press(Qt.Key_Down)
            compare(name(), "OST-TEST folder B")
            press(Qt.Key_Home)
            compare(name(), "OST-TEST folder A")
            press(Qt.Key_End)
            press(Qt.Key_Return)
            compare(d.here.id, "B")
            folders(d, "B", ["C"])
            tryVerify(() => name() === "OST-TEST folder C", 1000, "in it, on its first, now " + name())
            press(Qt.Key_Space)
            folders(d, "C", [])
            tryVerify(() => name() === "Create new folder", 1000, "an empty one: on Create new folder, now " + name())
            press(Qt.Key_Return)
            compare(name(), "Enter your folder name")
            press(Qt.Key_Escape)
            compare(name(), "Create new folder", "Esc leaves the name alone")
            verify(d.opened)
            tabTo("Parent folders")
            press(Qt.Key_Return)
            tryVerify(() => name() !== "Parent folders", 1000)
            press(Qt.Key_End)
            press(Qt.Key_Return)
            compare(d.here.id, "root")
            tryVerify(() => name() === "OST-TEST folder A", 1000, "up again, on its first folder, now " + name())
            // Moved on while a folder loads: the answer doesn't pull it back.
            press(Qt.Key_Return)
            compare(d.here.id, "A")
            compare(name(), "OST-TEST folder A", "it waits on the list, which has the folder's name")
            compare(focused().Accessible.role, Accessible.List)
            tabTo("Cancel")
            folders(d, "A", ["D"])
            wait(50)
            compare(name(), "Cancel", "the folders have come: it stays")
        }

        // An answer with an error doesn't leave the keyboard nowhere.
        function test_folders_that_dont_come() {
            const d = show("uploadTo")
            d.folders = ({})
            d.openFor("/nowhere/OST-TEST.txt")
            tryVerify(() => d.opened)
            tabTo("Change location")
            press(Qt.Key_Return)
            d.answer("driveFolders", {}, "no")
            compare(name(), "Create new folder")
            // Nor does it come back for the error once it was moved on.
            d.browseByKey({ id: "E", name: "OST-TEST folder E" }, true)
            tabTo("Cancel")
            d.answer("driveFolders", {}, "no")
            wait(50)
            compare(name(), "Cancel")
        }
    }
}
