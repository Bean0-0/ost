// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import com.ost.desktop
import "../qml" as Ost

// Meeting options by keyboard (MeetingOptionsDialog.qml, TASK-0857.04):
// Close, the tabs (one stop), each section's controls in their order, Apply
// while something changed; Enter and Space act once, the lists open with the
// keyboard in them, Esc closes an open list alone and otherwise the dialog,
// which asks first when something changed. Real key events, offscreen
// (tools/ci/qml-tests.sh).
Item {
    id: top
    width: 900
    height: 700

    Backend { id: backend }
    Component.onCompleted: Backends.core = backend
    Ost.Theme { id: theme }
    Item { id: opener; objectName: "opener"; focus: true }

    function opt(name, type, category, value, extra) {
        return Object.assign({ name: name, type: type, category: category, currentValue: value, isDisabled: false }, extra || {})
    }
    readonly property var ana: ({ mri: "8:a", upn: "ana@example.com", objectId: "a", tenantId: "t" })
    readonly property var ben: ({ mri: "8:b", upn: "ben@example.com", objectId: "b", tenantId: "t" })
    readonly property var cleo: ({ mri: "8:c", upn: "cleo@example.com", objectId: "c", tenantId: "t" })
    function base() {
        return [
            opt("AutoAdmittedUsers", "List", "MEETING_ACCESS", "EveryoneInCompany", { values: ["Everyone", "EveryoneInCompany", "OrganizerOnly"] }),
            opt("AllowPstnUsersToBypassLobby", "Boolean", "MEETING_ACCESS", false),
            opt("CoOrganizers", "PeopleSelection", "ROLES", undefined, { selectedPeople: [ana, ben], maxPeopleSelectionAllowed: 10 }),
            opt("PresenterOption", "List", "ROLES", "EveryoneInCompany", { values: ["EveryoneInCompany", "SpecifiedPeople", "OrganizerOnly"] }),
            opt("ManagedMode", "RadioGroup", "PRODUCTION_TOOLS", "On", { values: ["Off", "On", "Preview"] }),
            opt("StagingRoomEnabled", "Boolean", "PRODUCTION_TOOLS", false)
        ]
    }
    function premium() {
        return [
            opt("MeetingEndToEndEncryption", "Boolean", "ADVANCED_PROTECTION", false),
            opt("WatermarkVbssEnabled", "Boolean", "ADVANCED_PROTECTION", true),
            opt("WatermarkForScreenSharingPattern", "RadioGroup", "ADVANCED_PROTECTION", "tiled", { values: ["tiled", "single"] }),
            opt("WatermarkForScreenSharingOpacity", "Range", "ADVANCED_PROTECTION", 30, { minAllowedValue: 1, maxAllowedValue: 100 }),
            opt("RecorderOption", "List", "RECORDING_AND_TRANSCRIPTION", "OrganizersAndPresentersOnly", { values: ["OrganizerAndCoOrganizersOnly", "OrganizersAndPresentersOnly"] })
        ]
    }
    readonly property var strings: ({
        meetingsOptions_ManagedMode_Off: "Off", meetingsOptions_ManagedMode_On: "On", meetingsOptions_ManagedMode_Preview: "On with preview",
        meetingsOptions_WatermarkForScreenSharingPattern_tiled: "Repeated", meetingsOptions_WatermarkForScreenSharingPattern_single: "Single",
        meetingsOptions_WatermarkVbssEnabled_True_AlertMessage: "Some people will only hear the meeting.",
        meetingsOptions_WatermarkVbssEnabled_LearnMore: "example.com/watermark",
        meetingsOptions_RecorderOption_LockedBy_MeetingEndToEndEncryption: "Locked because end-to-end encryption is on."
    })
    function byName(list) { const m = {}; list.forEach(o => { m[o.name] = o }); return m }

    property var applied: []
    property var opened: []
    property int upgrades: 0
    Ost.MeetingOptionsDialog {
        id: dialog
        onApply: c => top.applied.push(c)
        onUpgrade: top.upgrades++
        function openLink(url) { top.opened.push(url) }
    }

    readonly property string coName: "Search for participants"

    KeyTestCase {
        id: walk
        name: "MeetingOptionsKeys"
        scene: dialog.contentItem

        function start(options) {
            dialog.people = {
                translations: top.strings, invitees: [top.ana, top.ben, top.cleo],
                people: { "8:a": "Ana", "8:b": "Ben", "8:c": "Cleo" }, organizer: { mri: "8:o", objectId: "o", upn: "o@example.com", tenantId: "t" }, tenantId: "t"
            }
            dialog.options = top.byName(options)
            opener.forceActiveFocus()
            dialog.open()
            tryCompare(dialog, "opened", true)
            waitForRendering(dialog.contentItem)
        }
        function init() {
            guard()
            top.applied = []
            top.opened = []
            top.upgrades = 0
        }
        function cleanup() {
            guarded()
            keyClick(Qt.Key_Escape)
            keyClick(Qt.Key_Escape)
            dialog.close()
            tryCompare(dialog, "visible", false)
            theme.highContrast = false
            dialog.changes = ({})
        }
        /// Tab until `name` has the focus.
        function tabTo(name) {
            for (let i = 0; i < 40; i++) {
                keyClick(Qt.Key_Tab)
                if (focusName() === name) { if (name !== top.coName) on(name); return }
            }
            fail("Tab never comes to \"" + name + "\"")
        }
        /// The keyboard is in a people picker's field (its brand line shows it).
        function onField(why) { tryVerify(() => focusName() === top.coName, 1000, (why || "") + " in the picker's field") }

        function test_the_order_of_the_stops() {
            start(top.base())
            tabs(["Close", "Meeting access", "Who can bypass the lobby?", "People dialing in can bypass the lobby", "Remove Ana"])
            keyClick(Qt.Key_Tab)
            onField()
            tabs(["Learn more", "Who can present", "On", "Enable green room"])
            keyClick(Qt.Key_Tab)
            on("Close", "nothing changed: Apply is no stop, and round")
            keyClick(Qt.Key_Backtab)
            on("Enable green room")
        }
        function test_the_premium_rows_order() {
            start(top.base().slice(0, 1).concat(top.premium()))
            tabs(["Close", "Meeting access", "Who can bypass the lobby?", "End-to-end encryption",
                  "Learn more", "Apply a watermark to shared content", "Repeated", "Transparency level", "Who can record and transcribe"])
        }
        function test_the_tabs() {
            start(top.base())
            tabs(["Close", "Meeting access"])
            keyClick(Qt.Key_Down)
            on("Roles")
            compare(dialog.currentSection, 0, "an arrow only moves")
            keyClick(Qt.Key_Up)
            keyClick(Qt.Key_Up)
            on("Production tools", "round")
            keyClick(Qt.Key_Return)
            compare(dialog.sections[dialog.currentSection].key, "PRODUCTION_TOOLS", "Enter goes to the section")
            on("Production tools")
            keyClick(Qt.Key_Backtab)
            on("Close")
            keyClick(Qt.Key_Tab)
            on("Production tools", "back in: the chosen tab")
            keyClick(Qt.Key_Home)
            keyClick(Qt.Key_Space)
            compare(dialog.currentSection, 0, "Space too")
        }
        // Tab from field to field scrolls the sections, and the tab follows.
        function test_the_sections_follow_the_keyboard() {
            start(top.base().concat(top.premium()))
            compare(dialog.currentSection, 0)
            tabTo("Who can record and transcribe")
            const at = focused().mapToItem(dialog.contentItem, 0, 0).y
            verify(at >= 78 && at + focused().height <= 493, "in sight: " + at)
            verify(dialog.currentSection > 0, "the tab went along: " + dialog.currentSection)
        }
        function test_a_list() {
            start(top.base())
            tabTo("Who can bypass the lobby?")
            compare(focused().Accessible.description, "People in my org and guests")
            keyClick(Qt.Key_Return)
            on("People in my org and guests", "the keyboard is in the list")
            keyClick(Qt.Key_Up)
            on("Everyone")
            keyClick(Qt.Key_Escape)
            on("Who can bypass the lobby?", "Esc: back on the dropdown")
            verify(dialog.opened)
            compare(dialog.dirty, false)
            keyClick(Qt.Key_Space)
            keyClick(Qt.Key_Up)
            keyClick(Qt.Key_Space)
            on("Who can bypass the lobby?")
            compare(dialog.changes, { AutoAdmittedUsers: "Everyone" })
        }
        // Changed, an open list's Esc still closes the list alone; the next
        // one is the dialog's, which asks.
        function test_escape_asks_when_something_changed() {
            start(top.base())
            tabTo("People dialing in can bypass the lobby")
            keyClick(Qt.Key_Space)
            compare(dialog.changes, { AllowPstnUsersToBypassLobby: true })
            keyClick(Qt.Key_Backtab)
            keyClick(Qt.Key_Down)
            on("People in my org and guests")
            keyClick(Qt.Key_Escape)
            on("Who can bypass the lobby?")
            verify(dialog.opened)
            keyClick(Qt.Key_Escape)
            on("Continue editing", "asked first")
            keyClick(Qt.Key_Tab)
            on("Discard")
            keyClick(Qt.Key_Tab)
            on("Continue editing", "the keyboard stays in it")
            keyClick(Qt.Key_Return)
            on("Who can bypass the lobby?", "back where it was")
            verify(dialog.opened)
            compare(dialog.changes, { AllowPstnUsersToBypassLobby: true })
            keyClick(Qt.Key_Escape)
            on("Continue editing")
            keyClick(Qt.Key_Escape)
            on("Who can bypass the lobby?", "Esc there goes on editing")
            keyClick(Qt.Key_Escape)
            tabs(["Discard"])
            keyClick(Qt.Key_Space)
            tryVerify(() => !dialog.visible)
            tryVerify(() => opener.activeFocus, 1000, "the focus back where it was")
            compare(top.applied, [])
        }
        // Closed by its window (the call has ended), its question goes too:
        // left open, it would hold the next one's Escape.
        function test_closed_from_outside_the_question_goes_too() {
            start(top.base())
            tabTo("People dialing in can bypass the lobby")
            keyClick(Qt.Key_Space)
            keyClick(Qt.Key_Escape)
            on("Continue editing")
            dialog.close()
            tryVerify(() => !dialog.visible)
            tryVerify(() => opener.activeFocus)
            start(top.base())
            keyClick(Qt.Key_Escape)
            tryVerify(() => !dialog.visible)
        }
        function test_escape_closes_an_unchanged_dialog() {
            start(top.base())
            tabTo("Who can present")
            keyClick(Qt.Key_Escape)
            tryVerify(() => !dialog.visible)
            tryVerify(() => opener.activeFocus)
            // Opened again it starts over.
            start(top.base())
            tabs(["Close"])
            keyClick(Qt.Key_Return)
            tryVerify(() => !dialog.visible)
        }
        function test_opened_again_it_starts_at_the_first_section() {
            start(top.base().concat(top.premium()))
            dialog.scrollTo(3)
            verify(dialog.currentSection === 3)
            keyClick(Qt.Key_Escape)
            tryVerify(() => !dialog.visible)
            start(top.base())
            compare(dialog.currentSection, 0)
            tabs(["Close", "Meeting access"])
        }
        function test_a_switch_and_apply() {
            start(top.base())
            tabTo("People dialing in can bypass the lobby")
            keyClick(Qt.Key_Space)
            compare(dialog.value("AllowPstnUsersToBypassLobby"), true)
            keyClick(Qt.Key_Return)
            compare(dialog.value("AllowPstnUsersToBypassLobby"), false)
            keyClick(Qt.Key_Enter)
            tabTo("Enable green room")
            keyClick(Qt.Key_Tab)
            on("Apply", "a stop once something changed")
            // (Its ring is around it, on the dialog.)
            ringSeenOn(theme.surface)
            keyClick(Qt.Key_Return)
            compare(top.applied, [{ AllowPstnUsersToBypassLobby: true }])
            on("Saving ...", "off while it's saved, it keeps the focus")
            keyClick(Qt.Key_Return)
            keyClick(Qt.Key_Space)
            compare(top.applied.length, 1, "and does nothing")
            dialog.answered(["AllowPstnUsersToBypassLobby"], [], false)
            on("Apply", "off again, the focus still there")
            keyClick(Qt.Key_Return)
            compare(top.applied.length, 1)
            verify(dialog.opened)
            keyClick(Qt.Key_Tab)
            on("Close")
        }
        function test_a_radio_group() {
            start(top.base())
            tabTo("On")
            compare(dialog.dirty, false, "Tab alone chooses nothing")
            keyClick(Qt.Key_Right)
            on("On with preview")
            compare(dialog.value("ManagedMode"), "Preview", "an arrow chooses")
            keyClick(Qt.Key_Right)
            on("Off", "round")
            compare(dialog.value("ManagedMode"), "Off")
            keyClick(Qt.Key_Up)
            on("On with preview")
            compare(dialog.value("ManagedMode"), "Preview")
            keyClick(Qt.Key_Down)
            on("Off")
            compare(dialog.value("ManagedMode"), "Off")
            keyClick(Qt.Key_Tab)
            on("Enable green room", "one stop")
            keyClick(Qt.Key_Backtab)
            on("Off", "back in: the chosen one")
        }
        // A reply with a value that isn't in the list: none chosen.
        function test_a_radio_group_with_none_chosen() {
            const o = top.base()
            Object.assign(o.find(x => x.name === "ManagedMode"), { currentValue: "Unknown", values: ["Off", "On"] })
            start(o)
            tabTo("Off")
            compare(dialog.dirty, false, "Tab alone chooses nothing")
            keyClick(Qt.Key_Space)
            compare(dialog.value("ManagedMode"), "Off")
        }
        function test_the_watermarks_cards_and_slider() {
            start(top.premium())
            tabTo("Repeated")
            keyClick(Qt.Key_Right)
            on("Single")
            compare(dialog.value("WatermarkForScreenSharingPattern"), "single")
            keyClick(Qt.Key_Tab)
            on("Transparency level")
            const v = () => dialog.value("WatermarkForScreenSharingOpacity")
            for (const s of [[Qt.Key_Right, 31], [Qt.Key_Up, 32], [Qt.Key_Left, 31], [Qt.Key_Down, 30], [Qt.Key_PageUp, 40], [Qt.Key_PageDown, 30],
                             [Qt.Key_Home, 1], [Qt.Key_Left, 1], [Qt.Key_End, 100], [Qt.Key_Right, 100]]) {
                keyClick(s[0])
                compare(v(), s[1])
            }
            compare(focused().Accessible.description, "100%")
        }
        function test_the_links() {
            start(top.base().slice(2, 4).concat(top.premium()))
            tabTo("Learn more")
            keyClick(Qt.Key_Return)
            compare(top.opened, ["https://example.com/watermark"], "the watermark's note")
            tabTo("Learn more")
            keyClick(Qt.Key_Space)
            compare(top.opened.length, 2)
            verify(top.opened[1].startsWith("https://support.microsoft.com/"), top.opened[1])
        }
        // End-to-end encryption locks Who can record: its lock is a stop
        // with its tip, the dropdown none.
        function test_a_locked_option() {
            start(top.premium())
            tabTo("End-to-end encryption")
            keyClick(Qt.Key_Space)
            on("End-to-end encryption", "the switch keeps the focus")
            tabTo("Transparency level")
            keyClick(Qt.Key_Tab)
            const lock = "Who can record and transcribe Locked because end-to-end encryption is on."
            on(lock)
            keyClick(Qt.Key_Return)
            keyClick(Qt.Key_Tab)
            on("Apply", "past the locked dropdown")
        }
        function test_the_people_picker() {
            start(top.base())
            tabTo("Remove Ana")
            keyClick(Qt.Key_Right)
            on("Remove Ben")
            keyClick(Qt.Key_Tab)
            onField()
            compare(focused().Accessible.description, "Choose co-organizers:")
            const picked = () => dialog.value("CoOrganizers").map(p => p.mri)
            keyClick(Qt.Key_Down)
            keyClick(Qt.Key_Return)
            compare(picked(), ["8:a", "8:b", "8:c"], "Down marks the one invitee left, Enter adds her")
            keyClick(Qt.Key_Left)
            on("Remove Cleo", "Left at the field's start: the last one picked")
            keyClick(Qt.Key_Left)
            on("Remove Ben")
            keyClick(Qt.Key_Delete)
            compare(picked(), ["8:a", "8:c"])
            onField("and never on to the next Remove:")
            keyClick(Qt.Key_Backtab)
            keyClick(Qt.Key_Return)
            compare(picked().length, 1, "Enter on one removes it, once")
            onField()
        }
        // Esc in the picker's open list, in a changed dialog.
        function test_escape_in_the_pickers_list() {
            start(top.base())
            tabTo(top.coName)
            keyClick(Qt.Key_Down)
            const picker = dialog.pickerForTest("CoOrganizers")
            verify(picker.open)
            keyClick(Qt.Key_Return)
            verify(dialog.dirty)
            keyClick(Qt.Key_Down)
            compare(picker.open, true)
            keyClick(Qt.Key_Escape)
            compare(picker.open, false, "the list alone")
            onField()
            verify(dialog.opened)
            keyClick(Qt.Key_Escape)
            on("Continue editing", "then the dialog, which asks")
        }
        function test_apply_goes_to_a_picker_that_must_name_someone() {
            const o = top.base()
            o.push(top.opt("SpecifiedPresenters", "PresenterSelection", "ROLES", undefined, { selectedPeople: [] }))
            start(o)
            dialog.change("PresenterOption", "SpecifiedPeople")
            tabTo("Apply")
            keyClick(Qt.Key_Return)
            compare(top.applied, [])
            onField("on the empty one:")
            keyClick(Qt.Key_Backtab)
            on("Who can present")
        }
        function test_the_outline_in_high_contrast() {
            theme.highContrast = true
            start(top.base())
            tabTo("People dialing in can bypass the lobby")
            keyClick(Qt.Key_Space)
            tabTo("Apply")
            // (Its ring is around it, on the dialog.)
            ringSeenOn(theme.surface)
            keyClick(Qt.Key_Escape)
            on("Continue editing")
            // (Its ring is around it, on the dialog.)
            ringSeenOn(theme.surface)
        }
    }
}
