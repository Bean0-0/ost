// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import com.ost.desktop
import "../qml" as Ost

// "Last seen 5 minutes ago" under the name in a 1:1's header while its
// person is away or offline, clear of the tabs. Offscreen
// (tools/ci/qml-tests.sh).
Item {
    id: root
    width: 1100
    height: 600

    Ost.Theme { id: theme }
    AppHostBackend { id: appHost }
    Backend { id: core }
    QtObject { id: chatBackend; property string currentChatId: "19:seen@unq.gbl.spaces" }
    Component.onCompleted: { Backends.core = core; Backends.chat = chatBackend; Backends.appHost = appHost }

    Ost.Conversation { id: pane; anchors.fill: parent; chatId: "19:seen@unq.gbl.spaces"; chatName: "Sam"; chatPhotoId: "8:orgid:sam" }

    TestCase {
        name: "LastSeen"
        when: windowShown

        function ago(minutes) { return new Date(Date.now() - minutes * 60000 - 5000).toISOString() }
        function see(presence, iso) { pane.chatPresence = presence; pane.peerNote = { text: "", lastSeen: iso } }
        function init() { pane.isGroup = false; pane.isChannel = false; root.width = 1100; see("", "") }

        function test_wording_data() {
            return [
                { tag: "now", p: "Away", m: 0, want: "Last seen Just now" },
                { tag: "one minute", p: "Away", m: 1, want: "Last seen 1 minute ago" },
                { tag: "minutes", p: "Offline", m: 5, want: "Last seen 5 minutes ago" },
                { tag: "hours", p: "BeRightBack", m: 130, want: "Last seen 2 hours ago" },
                { tag: "yesterday", p: "Offline", m: 30 * 60, want: "Last seen Yesterday" },
                { tag: "available", p: "Available", m: 5, want: "" },
                { tag: "busy", p: "Busy", m: 5, want: "" },
                { tag: "over a year", p: "Offline", m: 400 * 24 * 60, want: "" },
            ]
        }
        function test_wording(d) {
            see(d.p, ago(d.m))
            compare(pane.lastSeen, d.want)
        }
        function test_unknown_time_shows_nothing() {
            see("Offline", "")
            compare(pane.titleLine, "")
            pane.peerNote = null
            compare(pane.titleLine, "")
        }
        function test_only_in_a_one_on_one() {
            see("Offline", ago(5))
            pane.isGroup = true
            compare(pane.lastSeen, "")
        }
        // A name shorter than the line under it: the tabs start after the line.
        function test_the_line_is_whole_and_clear_of_the_tabs() {
            const find = (it, ok) => { if (ok(it)) return it; for (const c of it.children) { const r = find(c, ok); if (r) return r } return null }
            see("Offline", ago(5))
            waitForRendering(pane)
            const line = find(pane, i => i.text === "Last seen 5 minutes ago" && i.visible)
            const tabs = find(pane, i => i.objectName === "conversationTabs")
            verify(line && tabs && tabs.visible)
            verify(!line.truncated)
            const right = line.mapToItem(pane, line.width, 0).x
            verify(right <= tabs.mapToItem(pane, 0, 0).x, "line ends at " + right)
        }
    }
}
