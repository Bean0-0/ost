// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import com.ost.desktop
import "../qml" as Ost

// "/call": Enter calls the person Up and Down went to (TitleBar.qml,
// TASK-1272), wherever your top people loading late put them; gone, the
// first Enter only marks the first. Offscreen (tools/ci/qml-tests.sh).
Item {
    id: root
    width: 1280
    height: 800

    Ost.Theme { id: theme }
    Backend { id: backend; userMri: "8:orgid:me" }
    ChatBackend { id: chatBackend; currentChatId: "19:open@thread.v2" }
    CallBackend { id: callBackend }
    SettingsBackend { id: settingsBackend }
    FilesBackend { id: filesBackend }
    AppHostBackend { id: appHostBackend }
    Component.onCompleted: {
        Backends.core = backend
        Backends.chat = chatBackend
        Backends.call = callBackend
        Backends.settings = settingsBackend
        Backends.files = filesBackend
        Backends.appHost = appHostBackend
    }
    Ost.QuickMessageSender { id: sender; chats: chatBackend; me: "8:orgid:me" }
    Ost.TitleBar {
        id: bar
        width: root.width
        quickSender: sender
        property var searched: []
        property var called: []
        onSearchSubmitted: (text, filters) => searched = searched.concat([text])
        onStartCallWith: (mri, name) => called = called.concat([name])
    }

    TestCase {
        name: "SlashCallMarks"
        when: windowShown

        function init() {
            failOnWarning(/TypeError|ReferenceError|is not a function/)
            bar.leaveSlash()
            bar.gotoOn = false
            bar.setSearchText("")
            bar.searchFieldItem.focus = false
            bar.topPeople = []
            bar.searched = []; bar.called = []
            chatBackend.suggestJson = ""
            filesBackend.mockCalls = []
        }
        function find(from, test) {
            if (!from) return null
            if (test(from)) return from
            for (const c of from.children) { const r = find(c, test); if (r) return r }
            return null
        }
        function suggest() { return find(bar, it => it.groups !== undefined && it.options !== undefined && it.showPills !== undefined) }
        function lit() { const s = suggest(); return s.current >= 0 ? (s.options[s.current].title || s.options[s.current].name) : "" }
        function typed(t) {
            bar.setSearchText(t)
            bar.searchFieldItem.forceActiveFocus()
            tryVerify(() => suggest().visible, 2000)
        }

        function test_call_rings_the_person_marked() {
            typed("/")
            keyClick("c"); keyClick("a")
            compare(lit(), "call")
            keyClick(Qt.Key_Return)
            compare(bar.slashCmd, "call")
            const p = n => ({ name: n, plain_name: n, mri: "8:orgid:" + n.toLowerCase() })
            bar.topPeople = [p("Dee"), p("Dev")]
            keyClick(Qt.Key_Down)
            compare(lit(), "Dev")
            // (Your top people came in late, another one first.)
            bar.topPeople = [p("Dan"), p("Dee"), p("Dev")]
            compare(lit(), "Dev", "the mark went along")
            keyClick(Qt.Key_Return)
            compare(bar.called, ["Dev"])
        }

        function test_call_gone_only_marks_the_first() {
            typed("/")
            keyClick("c"); keyClick("a")
            keyClick(Qt.Key_Return)
            const p = n => ({ name: n, plain_name: n, mri: "8:orgid:" + n.toLowerCase() })
            bar.topPeople = [p("Dee"), p("Dev")]
            keyClick(Qt.Key_Down)
            bar.topPeople = [p("Dan"), p("Dee")]
            keyClick(Qt.Key_Return)
            compare(bar.called, [], "Enter calls nobody")
            compare(lit(), "Dan", "it marks the first")
            keyClick(Qt.Key_Return)
            compare(bar.called, ["Dan"])
        }
    }
}
