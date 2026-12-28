// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import "../qml" as Ost

// While a page lies over the calendar (an event's form, New event, an item
// of Outlook's, a personal account's event), what's behind it takes no key,
// whatever has the keyboard (TASK-1347): Enter in the grid once opened a new
// event in the form, over the one being written, without a question.
// Offscreen (tools/ci/qml-tests.sh).
Item {
    id: root
    width: 1500
    height: 900

    Ost.Theme { id: theme }
    // (A personal account: Enter in its grid opens OST's own form. A work
    // account's opens Outlook's page, a web view no QML test starts.)
    // (The app's own objects, as far as these tests need them.)
    QtObject {
        id: backend
        property bool personalAccount: true
        property string userOid: "me"
        function tenantId() { return "" }
        function safeRichHtml(h) { return h }
    }

    property Item cal: null

    TestCase {
        name: "CalendarBehindAPage"
        when: windowShown

        function init() {
            const c = Qt.createComponent(Qt.resolvedUrl("../qml/CalendarView.qml"))
            compare(c.status, Component.Ready, c.errorString())
            // (Tuesday, 12 January 2027, in its week.)
            const at = new Date(2027, 0, 12, 10), end = new Date(2027, 0, 12, 11)
            root.cal = createTemporaryObject(c, root, { width: 1500, height: 880, start: new Date(2027, 0, 11), events: [{
                id: "AAMkTile=", subject: "Tile", event_type: "singleInstance", is_organizer: true, organizer: "Test 4", organizer_address: "t4@example.com",
                response: "organizer", start_utc: at.toISOString(), end_utc: end.toISOString(), attendees: []
            }] })
            verify(root.cal)
        }

        function focused() { return root.Window.activeFocusItem }
        function within(it, o) {
            for (let p = it; p; p = p.parent) if (p === o) return true
            return false
        }
        /// The first item in `it` that `ok` takes.
        function find(it, ok) {
            if (ok(it)) return it
            for (let i = 0; i < it.children.length; i++) { const f = find(it.children[i], ok); if (f) return f }
            return null
        }

        // The grid, an event in it, the toolbar, the side pane, the month.
        function behind_data() {
            return [
                { tag: "the grid", focus: () => find(root.cal, i => i.Accessible.role === Accessible.Table && i.visible).forceActiveFocus() },
                { tag: "an event", focus: () => find(root.cal, i => i.ev && i.ev.subject === "Tile" && i.visible).forceActiveFocus() },
                { tag: "the toolbar", focus: () => find(root.cal, i => i.Accessible.name.indexOf("Jump to a specific date") > 0).forceActiveFocus() },
                { tag: "the side pane", focus: () => find(root.cal, i => i.Accessible.name.startsWith("Go to next month")).forceActiveFocus() },
                { tag: "the month", month: true, focus: () => find(root.cal, i => i.visible && i.modelData && i.modelData.ev && i.modelData.ev.subject === "Tile").forceActiveFocus() }
            ]
        }

        function test_no_key_behind_an_open_form_data() { return behind_data() }
        function test_no_key_behind_an_open_form(d) {
            if (d.month) root.cal.view = "month"
            // (The keyboard is there with no form open: the test looks at
            // the right thing.)
            d.focus()
            const before = focused()
            verify(before && within(before, root.cal), "without a form it takes the keyboard")
            root.cal.openForm(new Date(2027, 0, 12, 10), [], null)
            const form = root.cal.pageFormForTest()
            tryVerify(() => root.cal.formOpen && within(focused(), form), 3000, "the form is open, with the keyboard")
            form.typeTitleForTest("Mine")
            const title = focused()
            compare(title.text, "Mine")
            const start = form.startAt.getTime()

            before.forceActiveFocus()
            verify(!before.activeFocus, "it takes no keyboard behind the form")
            const sel = [root.cal.selStart, root.cal.selEnd].join()
            for (const k of [Qt.Key_Down, Qt.Key_Return, Qt.Key_Delete, Qt.Key_Left, Qt.Key_Space, Qt.Key_N]) keyClick(k)
            wait(50)
            compare([root.cal.selStart, root.cal.selEnd].join(), sel, "the grid's time stays")
            compare(title.text, "Mine", "what was typed is still there")
            compare(form.startAt.getTime(), start)
        }

        // Opened without taking the keyboard: what had it lets go of it.
        function test_the_grid_lets_go_when_a_page_opens_data() {
            return [
                { tag: "an event's form", page: () => root.cal.formLayerForTest },
                { tag: "New event", page: () => find(root.cal, i => i.z === 11 && i.autoClose === undefined && i.width === root.cal.width) },
                { tag: "an item of Outlook's", page: () => find(root.cal, i => i.z === 11 && i.autoClose !== undefined) },
                { tag: "a personal account's event", page: () => find(root.cal, i => i.z === 10 && i.color !== undefined && i.windowed === undefined && !i.visible && i.width === root.cal.width) }
            ]
        }
        function test_the_grid_lets_go_when_a_page_opens(d) {
            find(root.cal, i => i.Accessible.role === Accessible.Table && i.visible).forceActiveFocus()
            const grid = focused()
            verify(grid.activeFocus)
            const page = d.page()
            verify(page && !page.visible, "the page, shut")
            page.visible = true
            verify(!grid.activeFocus, "the grid has no keyboard behind the page")
            keyClick(Qt.Key_Down)
            page.visible = false
            find(root.cal, i => i.Accessible.role === Accessible.Table && i.visible).forceActiveFocus()
            verify(grid.activeFocus, "and it takes the keyboard again once the page is shut")
        }
    }
}
