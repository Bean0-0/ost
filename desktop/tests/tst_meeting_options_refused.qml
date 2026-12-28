// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import com.ost.desktop
import "../qml" as Ost

// An Apply in Meeting options that the service refuses, whole or in part
// (MeetingOptionsDialog.qml, TASK-1132), as Teams 26334's dialog does it:
// while the save is on its way every option and Apply are off ("Saving
// ..."); then "Something went wrong. Try again." 10 px before Apply until
// the next change, the refused changes kept and Apply on. In a call they go
// back to the meeting's values, as in Teams' panel there. Offscreen
// (tools/ci/qml-tests.sh).
Item {
    id: top
    width: 900
    height: 700

    Backend { id: backend; mockReturns: ({ regionalFormatsJson: JSON.stringify({ shortTime: "h:mm AP", longTime: "h:mm:ss AP", shortDate: "M/d/yyyy", shortDateNoYear: "M/d", longDate: "dddd, MMMM d, yyyy", longDateNoYear: "dddd, MMMM d" }), shareGate: JSON.stringify({ enabled: true, tip: "" }) }) }
    ChatBackend { id: chatBackend }
    CallBackend { id: callBackend; mockReturns: ({ phoneNumberCheck: JSON.stringify({ enabled: false }), audioDevices: JSON.stringify({ known: false, inputs: [], outputs: [], micNamed: false }) }) }
    SettingsBackend { id: settingsBackend }
    FilesBackend { id: filesBackend }
    AppHostBackend { id: appHostBackend }
    CalendarBackend { id: calendarBackend }
    QtObject { id: window; property var appTheme: theme; property bool callsDark: false; property var syncedProps: ({}); property bool zoomShortcuts: false }
    Ost.Theme { id: theme }
    Ost.VideoEffectsState { id: videoEffects }
    Ost.AvatarHost { id: avatarHost }
    Component.onCompleted: {
        Backends.core = backend; Backends.chat = chatBackend; Backends.call = callBackend
        Backends.settings = settingsBackend; Backends.files = filesBackend; Backends.appHost = appHostBackend; Backends.calendar = calendarBackend
    }

    function opt(name, type, category, value, extra) {
        return Object.assign({ name: name, type: type, category: category, currentValue: value, isDisabled: false }, extra || {})
    }
    /// The meeting's options as a reply lists them.
    function list(lobby, dialIn) {
        return [
            opt("AutoAdmittedUsers", "List", "MEETING_ACCESS", lobby, { values: ["Everyone", "EveryoneInCompany", "OrganizerOnly"] }),
            opt("AllowPstnUsersToBypassLobby", "Boolean", "MEETING_ACCESS", dialIn),
            opt("PresenterOption", "List", "ROLES", "EveryoneInCompany", { values: ["EveryoneInCompany", "SpecifiedPeople", "OrganizerOnly"] }),
            opt("SpecifiedPresenters", "PresenterSelection", "ROLES", undefined, { selectedPeople: [] })
        ]
    }
    function byName(l) { const m = {}; l.forEach(o => { m[o.name] = o }); return m }
    readonly property var both: ["AutoAdmittedUsers", "AllowPstnUsersToBypassLobby"]

    property var applied: []
    Ost.MeetingOptionsDialog {
        id: dialog
        onApply: c => top.applied.push(c)
    }

    readonly property string mine: "https://teams.live.com/meet/9311111111111"
    Loader {
        id: made
        active: false
        sourceComponent: Ost.PersonalEventPage { visible: false; width: 600; height: 400 }
    }

    KeyTestCase {
        id: walk
        name: "MeetingOptionsRefused"
        scene: dialog.contentItem

        function init() {
            guard()
            top.applied = []
            dialog.keepRefused = true
            dialog.options = top.byName(top.list("EveryoneInCompany", false))
            dialog.open()
            tryCompare(dialog, "opened", true)
            waitForRendering(dialog.contentItem)
        }
        function cleanup() {
            dialog.forget()
            dialog.close()
            tryCompare(dialog, "visible", false)
            guarded()
        }
        function line(d) { return findChild((d || dialog).contentItem, "optionsSaveFailed") }
        function applyButton(d) { return findChild((d || dialog).contentItem, "applyOptions") }
        /// Both options changed and Apply clicked.
        function applyBoth() {
            dialog.change("AutoAdmittedUsers", "OrganizerOnly")
            dialog.change("AllowPstnUsersToBypassLobby", true)
            mouseClick(applyButton())
            compare(top.applied.length, 1)
            verify(dialog.saving)
        }

        // One of two refused: the other is set, the refused one stays as
        // picked, Apply is on for another try, and that is said.
        function test_one_refused() {
            applyBoth()
            verify(!line().visible, "nothing said before the answer")
            dialog.options = top.byName(top.list("OrganizerOnly", false))
            dialog.answered(top.both, ["AllowPstnUsersToBypassLobby"], false)
            verify(!dialog.saving)
            verify(line().visible, "said")
            compare(line().text, "Something went wrong. Try again.")
            compare(applyButton().x - line().x - line().width, 10)
            compare(dialog.changes, { AllowPstnUsersToBypassLobby: true })
            compare(dialog.value("AutoAdmittedUsers"), "OrganizerOnly")
            mouseClick(applyButton())
            compare(top.applied[1], { AllowPstnUsersToBypassLobby: true }, "again, the refused one alone")
            verify(!line().visible)
            dialog.options = top.byName(top.list("OrganizerOnly", true))
            dialog.answered(["AllowPstnUsersToBypassLobby"], [], false)
            verify(!line().visible)
            verify(!dialog.dirty)
        }
        // Nothing saved: every change stays.
        function test_all_failed() {
            applyBoth()
            dialog.answered(top.both, [], true)
            verify(line().visible)
            compare(Object.keys(dialog.changes), top.both)
            // The next change takes the sentence away.
            dialog.change("AllowPstnUsersToBypassLobby", false)
            verify(!line().visible)
            verify(applyButton().usable)
        }
        // Everything saved: nothing said, nothing left to apply.
        function test_all_saved() {
            applyBoth()
            dialog.options = top.byName(top.list("OrganizerOnly", true))
            dialog.answered(top.both, [], false)
            verify(!line().visible)
            verify(!dialog.dirty)
            verify(!applyButton().usable)
        }
        // On its way: Apply and every option are off, a second Apply sends
        // nothing, Close asks; another Apply's answer changes nothing.
        function test_while_it_is_saved() {
            const w = applyButton().width
            applyBoth()
            const b = applyButton()
            compare(b.Accessible.name, "Saving ...")
            verify(!b.usable)
            verify(b.width > w, "room for the spinner and its words")
            compare(b.x + b.width, dialog.width - 24)
            for (const n of ["AutoAdmittedUsers", "AllowPstnUsersToBypassLobby", "PresenterOption"])
                verify(findChild(dialog.contentItem, "row_" + n).locked, n)
            mouseClick(b)
            dialog.tryApply()
            compare(top.applied.length, 1)
            dialog.answered(["AllowPstnUsersToBypassLobby"], [], false)
            verify(dialog.saving, "another Apply's")
            keyClick(Qt.Key_Escape)
            verify(dialog.opened, "asks first")
            keyClick(Qt.Key_Escape)
            verify(dialog.opened)
            dialog.answered(top.both, [], false)
            verify(!findChild(dialog.contentItem, "row_AutoAdmittedUsers").locked)
            compare(b.Accessible.name, "Apply")
            compare(b.width, w)
        }
        // In a call the refused one goes back to the meeting's value.
        function test_one_refused_in_a_call() {
            dialog.keepRefused = false
            applyBoth()
            dialog.options = top.byName(top.list("OrganizerOnly", false))
            dialog.answered(top.both, ["AllowPstnUsersToBypassLobby"], false)
            verify(line().visible)
            verify(!dialog.dirty)
            compare(dialog.value("AllowPstnUsersToBypassLobby"), false)
        }
        // A picker that must name someone is shown instead, with the same
        // sentence; nothing is sent.
        function test_an_empty_picker() {
            dialog.change("PresenterOption", "SpecifiedPeople")
            mouseClick(applyButton())
            compare(top.applied, [])
            verify(line().visible)
            verify(!dialog.saving)
        }
        // Closed over it and opened again, nothing of it is left.
        function test_opened_again() {
            applyBoth()
            dialog.answered(top.both, [], true)
            dialog.close()
            tryCompare(dialog, "visible", false)
            dialog.open()
            tryCompare(dialog, "opened", true)
            verify(!line().visible)
            verify(!dialog.dirty)
        }

        // A personal account's event page hands its answers on.
        function test_a_personal_event() {
            dialog.close()
            tryCompare(dialog, "visible", false)
            made.active = true
            const page = made.item
            page.event = ({ id: "p1", join_url: top.mine })
            page.openOptions()
            const answer = r => Object.assign({ meeting: { links: { join: top.mine } }, options: top.list("EveryoneInCompany", false), translations: {} }, r || {})
            page.actionDone("personalMeetingOptions", answer(), "")
            const d = page.optionsDialogForTest()
            tryCompare(d, "opened", true)
            d.change("AllowPstnUsersToBypassLobby", true)
            d.tryApply()
            page.actionDone("setPersonalMeetingOptions", { meeting: { links: { join: top.mine } }, applied: ["AllowPstnUsersToBypassLobby"] }, "Meeting options: 500")
            verify(line(d).visible, "failed")
            verify(d.dirty)
            d.tryApply()
            page.actionDone("setPersonalMeetingOptions", answer({ applied: ["AllowPstnUsersToBypassLobby"], unconfirmed: ["AllowPstnUsersToBypassLobby"] }), "")
            verify(line(d).visible, "refused")
            verify(d.dirty)
            d.tryApply()
            page.actionDone("setPersonalMeetingOptions", answer({ applied: ["AllowPstnUsersToBypassLobby"], unconfirmed: [] }), "")
            verify(!line(d).visible, "saved")
            verify(!d.dirty)
            d.close()
            tryCompare(d, "visible", false)
        }

        // The call window's answer comes with the options (call_controls_json).
        function test_the_call_window() {
            const c = Qt.createComponent(Qt.resolvedUrl("../qml/CallWindow.qml"))
            compare(c.status, Component.Ready, c.errorString())
            const w = createTemporaryObject(c, top, { barMounted: true })
            verify(w)
            const d = w.optionsDialogForTest()
            const shows = (l, r) => { w.controlsOptions = top.byName(l); w.controlsPeople = Object.assign({ options: l }, r || {}) }
            shows(top.list("EveryoneInCompany", false))
            d.change("AutoAdmittedUsers", "OrganizerOnly")
            d.change("AllowPstnUsersToBypassLobby", true)
            d.tryApply()
            shows(top.list("EveryoneInCompany", false))
            verify(d.saving, "a read's answer is not the Apply's")
            shows(top.list("OrganizerOnly", false), { answer: 1, applied: top.both, unconfirmed: ["AllowPstnUsersToBypassLobby"], error: "" })
            verify(!d.saving)
            verify(d.saveFailed, "refused: said")
            verify(!d.dirty)
            compare(d.value("AutoAdmittedUsers"), "OrganizerOnly")
            compare(d.value("AllowPstnUsersToBypassLobby"), false)
            d.change("AllowPstnUsersToBypassLobby", true)
            d.tryApply()
            shows(top.list("OrganizerOnly", false), { answer: 2, applied: ["AllowPstnUsersToBypassLobby"], unconfirmed: ["AllowPstnUsersToBypassLobby"], error: "403" })
            verify(d.saveFailed, "failed: said")
            compare(d.changes, { AllowPstnUsersToBypassLobby: true }, "and kept for another try")
            // The call moves to another meeting.
            w.controlsOptions = ({}); w.controlsPeople = ({})
            verify(!d.dirty)
            verify(!d.saveFailed)
        }
    }
}
