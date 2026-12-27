// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import com.ost.desktop
import "../qml" as Ost

// Enter takes the one Up and Down marked, not whoever took its row when a new
// answer came in (TASK-1272): the voicemail and forwarding picker saves its
// choice at once, the call's People pane rings the person into the call.
// Gone from the answer, the first Enter only marks the first; a row under a
// pointer that didn't move takes no mark. Real key events, offscreen
// (tools/ci/qml-tests.sh).
Item {
    id: top
    width: 600
    height: 400

    Ost.Theme { id: theme }
    Backend { id: backend }
    ChatBackend { id: chatBackend }
    Component.onCompleted: { Backends.core = backend; Backends.chat = chatBackend }
    Ost.VoicemailTransferPicker {
        id: vm
        onPicked: (mri, oid, name) => t.saved.push(name)
    }
    Ost.PeoplePane {
        id: pane
        x: 0; y: 60; width: 360; height: 330
        canInvite: true
        onInvite: (mri, name) => t.rung.push(name)
    }

    TestCase {
        id: t
        name: "PickerMarks"
        when: windowShown
        property var saved: []
        property var rung: []
        function cleanup() { mouseMove(vmBox(), 1, 1) }
        function init() {
            failOnWarning(/TypeError|ReferenceError|is not a function/)
            saved = []
            rung = []
            pane.people = []
            // (Whatever a test left typed goes: a failed one leaves it.)
            vmBox().text = ""
            inviteBox().text = ""
            vm.forceActiveFocus()
        }
        function find(from, test) {
            if (!from) return null
            if (test(from)) return from
            for (const c of from.children) { const r = find(c, test); if (r) return r }
            return null
        }
        // (The answer comes before the typing: this list's `visible` loops
        // when it opens empty.)
        function answer(names) {
            vm.people = names.map(n => ({ id: n.toLowerCase(), name: n }))
            vm.peopleQuery = "de"
        }
        function vmBox() { return vm.children[0].children.find(c => c.Accessible.role === Accessible.EditableText) }
        function typeDe() { vm.typeForTest("de") }
        function marked() { const r = vm.rows[vm.current]; return r ? r.name : "" }
        function vmRow(name) { return find(vm.Window.window.contentItem, it => it.modelData !== undefined && it.modelData !== null && it.modelData.name === name && it.modelData.kind === "person") }
        function laidOut() { tryVerify(() => vmRow("Dot") && vmRow("Dot").mapToItem(null, 0, 0).y > vmRow("Dee").mapToItem(null, 0, 0).y, 2000) }

        function test_the_mark_stays_on_its_person() {
            answer(["Dee", "Dev"])
            typeDe()
            keyClick(Qt.Key_Down)
            compare(marked(), "Dev")
            // (More come in for what was typed, in another order.)
            answer(["Dan", "Dot", "Dev"])
            compare(marked(), "Dev", "the mark went along")
            keyClick(Qt.Key_Return)
            compare(saved, ["Dev"], "the one marked is saved")
        }

        function test_gone_enter_only_marks_the_first() {
            answer(["Dee", "Dev"])
            typeDe()
            keyClick(Qt.Key_Down)
            answer(["Dan", "Dee"])
            compare(marked(), "", "gone: nothing marked")
            keyClick(Qt.Key_Return)
            compare(saved, [], "Enter saves nobody")
            compare(marked(), "Dan", "it marks the first")
            keyClick(Qt.Key_Return)
            compare(saved, ["Dan"], "a second Enter saves it")
        }

        // The list opens again under a pointer at rest on its first row.
        function test_a_list_opening_under_a_still_pointer_takes_no_mark() {
            answer(["Dee", "Dev", "Dot"])
            typeDe()
            laidOut()
            mouseMove(vmRow("Dee"), 30, 25); mouseMove(vmRow("Dee"), 32, 25)
            compare(marked(), "Dee", "a moved pointer marks")
            keyClick(Qt.Key_Escape)
            tryVerify(() => !vmRow("Dee") || !vmRow("Dee").visible, 2000)
            typeDe()
            laidOut()
            wait(100)
            compare(vm.markedMri, "", "no arrows, no move: no mark")
            keyClick(Qt.Key_Down)
            compare(marked(), "Dev")
            keyClick(Qt.Key_Return)
            compare(saved, ["Dev"])
        }

        // The pointer moved while the list was shut.
        function test_a_list_opening_under_a_pointer_moved_while_shut_takes_no_mark() {
            answer(["Dee", "Dev", "Dot"])
            typeDe()
            laidOut()
            const first = vmRow("Dee").mapToItem(null, 30, 25)
            mouseMove(vmRow("Dev"), 30, 25); mouseMove(vmRow("Dev"), 32, 25)
            compare(marked(), "Dev", "a moved pointer marks")
            keyClick(Qt.Key_Escape)
            tryVerify(() => !vmRow("Dee") || !vmRow("Dee").visible, 2000)
            mouseMove(vm.Window.window.contentItem, first.x, first.y)
            typeDe()
            laidOut()
            wait(100)
            compare(vm.markedMri, "", "no move the list saw: no mark")
            keyClick(Qt.Key_Return)
            compare(saved, ["Dee"])
        }

        // The call's People pane: its options come from a search answer and
        // leave out whoever is in the call.
        function inviteBox() { return find(pane, it => it.Accessible.role === Accessible.EditableText && it.Accessible.name === pane.invitePlaceholder) }
        function picker() { return find(pane, it => it.markedMri !== undefined && it.tag !== undefined) }
        function found(names) {
            backend.eventsReply(picker().tag, JSON.stringify({ q: "de", people: names.map(n => ({ mri: "8:orgid:" + n.toLowerCase(), name: n })) }))
        }
        function lit() { const p = picker(); const o = p.options[p.highlighted]; return p.keyed && o ? o.name : "" }
        function typeInvite() { inviteBox().forceActiveFocus(); keyClick("d"); keyClick("e") }

        function test_invite_rings_the_one_marked() {
            typeInvite()
            found(["Dee", "Dev"])
            keyClick(Qt.Key_Down)
            compare(lit(), "Dev")
            found(["Dan", "Dot", "Dev"])
            compare(lit(), "Dev", "the mark went along")
            keyClick(Qt.Key_Return)
            compare(rung, ["Dev"])
        }

        function test_invite_after_someone_joined() {
            typeInvite()
            found(["Dee", "Dev", "Dot"])
            keyClick(Qt.Key_Down)
            compare(lit(), "Dev")
            // (Dee joins the call: the options leave her out.)
            pane.people = [{ id: "8:orgid:dee", name: "Dee" }]
            compare(lit(), "Dev", "the mark went along (Dee joined)")
            keyClick(Qt.Key_Return)
            compare(rung, ["Dev"], "the one marked, not who took the row")
        }

        function test_invite_gone_only_marks_the_first() {
            typeInvite()
            found(["Dee", "Dev"])
            keyClick(Qt.Key_Down)
            found(["Dan", "Dee"])
            compare(lit(), "", "gone: nothing marked")
            keyClick(Qt.Key_Return)
            compare(rung, [], "Enter rings nobody")
            compare(lit(), "Dan", "it marks the first")
            keyClick(Qt.Key_Return)
            compare(rung, ["Dan"])
        }
    }
}
