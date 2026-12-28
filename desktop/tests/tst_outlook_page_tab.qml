// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import com.ost.desktop
import "../qml" as Ost

// Tab and Shift+Tab on Outlook's event page (TASK-1347, TASK-0857.02): from
// the title, where the page opens, through every stop once (the title strip,
// the command bar, the page, its pane), round and round, the same way back,
// and from the app bar into the page; never to the calendar behind it. (Once
// the form's handlers kept both keys and did nothing with them, as the page
// had no order of its own.) In the calendar, as in the app; offscreen
// (tools/ci/qml-tests.sh).
Item {
    id: root
    width: 1584
    height: 900

    Ost.Theme { id: theme }
    Backend { id: backend; mockReturns: ({ regionalFormatsJson: JSON.stringify({ shortTime: "h:mm AP", longTime: "h:mm:ss AP", shortDate: "M/d/yyyy", longDate: "dddd, MMMM d, yyyy" }) }) }
    Component.onCompleted: Backends.core = backend
    ChatBackend { id: chatBackend }
    SettingsBackend { id: settingsBackend }
    CalendarBackend { id: calendarBackend }
    AppHostBackend { id: appHostBackend }

    // The app bar's part.
    Rectangle { id: rail; width: 60; height: 20; activeFocusOnTab: true; Accessible.name: "Activity" }
    property Item cal: null
    // What the page passes on.
    property var passed: []
    Item {
        id: around
        x: 80; width: 1504; height: 900
        Keys.onPressed: e => { if (e.key !== Qt.Key_Control && e.key !== Qt.Key_Shift) root.passed = root.passed.concat([e.key]) }
    }

    TestCase {
        name: "OutlookPageTab"
        when: windowShown

        function init() {
            const c = Qt.createComponent(Qt.resolvedUrl("../qml/CalendarView.qml"))
            compare(c.status, Component.Ready, c.errorString())
            root.cal = createTemporaryObject(c, around, { width: 1504, height: 900, events: [] })
            verify(root.cal)
        }

        function focused() { return root.Window.activeFocusItem }
        function name() { return focused() ? String(focused().Accessible.name) : "nothing" }
        function open(kind) {
            const mine = kind === "own"
            root.cal.openPage({
                id: "AAMkTab=", subject: "Plan", event_type: "singleInstance", is_organizer: mine,
                organizer: "Test 4", organizer_address: "t4@example.com", response: mine ? "organizer" : "notResponded",
                response_requested: true, start_utc: "2027-01-12T18:00:00Z", end_utc: "2027-01-12T18:30:00Z", attendees: []
            }, "")
            const form = root.cal.pageFormForTest()
            tryVerify(() => form.outlookPage && root.cal.formShownForTest(), 3000, "Outlook's page is open")
            return form
        }
        // The names of the stops `n` Tabs reach.
        function walk(mods, n) {
            const out = []
            for (let i = 0; i < n; i++) { keyClick(Qt.Key_Tab, mods); out.push(name()) }
            return out
        }

        // (The bar is one stop: its name is the button in it.)
        readonly property var stops: ["Open in new window", "Close", "Event", "Add title", "Invite required attendees",
                                      "Tracking", "Response options", "Scheduler", "Add location", "Microsoft Teams meeting",
                                      "Type details for this new meeting"]

        // (In the description Tab types a tab, as in Teams' own form.)
        function test_tab_goes_on_from_the_title() {
            open("own")
            tryVerify(() => name() === "Add title", 3000, "the page opens on the title")
            compare(walk(Qt.NoModifier, 7), stops.slice(4))
            const before = focused()
            keyClick(Qt.Key_Tab)
            compare(focused(), before, "in the description Tab types")
        }

        // Each stop is one Qt's own Tab reaches too (else it would pass it
        // by), and has a name; the bar's is its focused button's.
        function test_every_stop_is_qts_and_has_a_name_data() { return [{ tag: "own" }, { tag: "invitation" }] }
        function test_every_stop_is_qts_and_has_a_name(d) {
            const form = open(d.tag)
            if (d.tag === "own") {
                form.recurrence = form.repeatTo("week", 1, [1], new Date(form.startAt), null)
                form.timeOpen = true
                form.showOptional = true
            }
            wait(50)
            const chain = form.tabChain()
            verify(chain.length > (d.tag === "own" ? 15 : 5), chain.length + " stops")
            compare(chain.filter(it => !it.activeFocusOnTab).map(it => String(it.Accessible.name)), [])
            compare(chain.filter(it => !it.Accessible.name && it.homeEnd === undefined).map(String), [])
        }

        // Every stop once each way, and round.
        function test_shift_tab_goes_round_the_page() {
            const form = open("own")
            tryVerify(() => name() === "Add title", 3000, "the page opens on the title")
            const chain = form.tabChain()
            const at = chain.indexOf(focused())
            compare(at, 3, "after the strip and the bar")
            const back = walk(Qt.ShiftModifier, chain.length)
            compare(back.slice(0, 4), ["Event", "Close", "Open in new window", "Tracking, Visible"])
            compare(back.slice(-8), stops.slice(3).reverse())
            compare(name(), "Add title", "round to where it began")
            walk(Qt.ShiftModifier, 4)
            compare(name(), "Tracking, Visible", "on the last stop")
            compare(walk(Qt.NoModifier, 4), stops.slice(0, 4), "and Tab from the last stop to the first")
        }

        function test_tab_stays_on_an_invitations_page() {
            const form = open("invitation")
            tryVerify(() => focused() === form, 3000, "the page has the keyboard")
            const n = form.tabChain().length
            const on = walk(Qt.NoModifier, n)
            compare(on.slice(0, 2), stops.slice(0, 2))
            compare(on[n - 1], "Tracking, Visible")
            compare(walk(Qt.NoModifier, 1), [on[0]], "round")
            compare(walk(Qt.ShiftModifier, n), on.slice().reverse(), "and the same way back")
        }

        function test_tab_from_the_app_bar_goes_into_the_page_data() {
            return [
                { tag: "Tab", mods: Qt.NoModifier, first: "Add title" },
                { tag: "Shift+Tab", mods: Qt.ShiftModifier, first: "Tracking, Visible" }
            ]
        }
        function test_tab_from_the_app_bar_goes_into_the_page(d) {
            open("own")
            tryVerify(() => name() === "Add title", 3000)
            rail.forceActiveFocus()
            compare(walk(d.mods, 1), [d.first])
        }

        // Ctrl+Tab isn't the page's: what lies around it gets the key.
        // The page turns to reading while the body has the keyboard: once the
        // focus moves on, the body is no stop any more.
        function test_the_body_is_no_stop_once_the_page_is_read() {
            const form = open("own")
            for (let i = 0; i < 20 && name() !== "Type details for this new meeting"; i++) keyClick(Qt.Key_Tab)
            const body = focused()
            compare(body.Accessible.name, "Type details for this new meeting")
            compare(body.readOnly, false)
            form.mode = "view"
            tryCompare(body, "readOnly", true)
            verify(form.outlookPage, "still Outlook's page")
            rail.forceActiveFocus(Qt.TabFocusReason)
            compare(body.activeFocusOnTab, false)
        }

        function test_the_page_passes_ctrl_tab_on() {
            open("own")
            tryVerify(() => name() === "Add title", 3000)
            root.passed = []
            keyClick(Qt.Key_Tab, Qt.ControlModifier)
            compare(root.passed, [Qt.Key_Tab])
            keyClick(Qt.Key_Backtab, Qt.ControlModifier)
            compare(root.passed, [Qt.Key_Tab, Qt.Key_Backtab])
            compare(name(), "Add title")
        }
    }
}
