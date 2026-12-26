// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

// The meeting form's popups (MeetingForm.qml), each in one list
// (TASK-0857.03): its dialogs, which tst_meeting_form_dialogs.qml opens one
// by one, and those that aren't dialogs, each with its reason.
// meeting_form_dialogs.test.mjs counts MeetingForm.qml's popups against
// these lists, so a new popup in no list (or a list naming one that's gone)
// is red.

/// The dialogs the table test opens: Tab and Shift+Tab reach each visible,
/// enabled button and stay inside; Enter and Space press it once.
export const dialogs = [
    "recDialog", "cancelDialog", "forwardDialog", "outlookCancel", "audienceDialog",
    "editSeriesDialog", "rsvpDialog", "rsvpPop", "discardDialog"
];

/// Dialogs of the form in files of their own, still without their stops:
/// the task's next pull request (TASK-0857.03).
export const nextPr = ["meetingTabDialog", "emailReminderDialog", "newCategoryDialog"];

/// Popups that aren't dialogs, with the reason.
export const notDialogs = {
    // Menus: their own keyboard (MenuPopup.qml: arrows, Enter, Esc).
    tabMoreMenu: "menu", addedTabMenu: "menu", addedTabChevronMenu: "menu", obAnswerMenu: "menu",
    obRespMoreMenu: "menu", pageCancelMenu2: "menu", obShareMenu: "menu", obShowAsMenu: "menu",
    obReminderMenu: "menu", obCatsMenu: "menu", obPrivateMenu: "menu", obMoreMenu: "menu",
    pageCancelMenu: "menu", showAsMenu: "menu", pageCategoryMenu: "menu", newReminderMenu: "menu",
    categoryMenu: "menu", newPrivateMenu: "menu", seriesMenu: "menu", calPickMenu: "menu",
    repeatMenu: "menu", styleMenu: "menu", achipMenu: "menu", attachMenu: "menu",
    trackMoreMenu: "menu", unitMenu: "menu", respMenu: "menu", everyMenu: "menu",
    unitMenu2: "menu", pdMenu: "menu",
    // Lists under a field: the keys stay in the field (TASK-0857.01).
    suggest: "list under a field", channelPicker: "list under a field", timeList: "list under a field",
    // The charm grid: Outlook's page, its cells by keyboard with that page (TASK-0857.02).
    charmPop: "Outlook page's charm grid",
    reschedWhy: "tooltip, no buttons",
    // The system's file dialogs (QtQuick.Dialogs).
    pictureDialog: "system file dialog", attachDialog: "system file dialog", uploadFileDialog: "system file dialog"
};

/// The popup declarations in a QML source: their ids, in order. A popup is
/// a Popup, a MenuPopup, a FileDialog or one of the form's dialog types.
export const popupTypes = ["Popup", "MenuPopup", "FileDialog", "DiscardEventDialog", "MeetingTabDialog", "OutlookEmailReminder", "OutlookNewCategory"];
export function popupIds(source) {
    const lines = source.split("\n");
    const ids = [];
    const start = new RegExp("^\\s*(?:" + popupTypes.join("|") + ")\\s*\\{");
    for (let i = 0; i < lines.length; i++) {
        if (!start.test(lines[i].replace(/\/\/.*$/, ""))) continue;
        // (Its id: on the same line, or among the next few.)
        let id = null;
        for (let j = i; j < Math.min(i + 6, lines.length) && !id; j++) {
            const m = lines[j].match(/\bid:\s*(\w+)/);
            if (m) id = m[1];
        }
        ids.push(id || "(no id, line " + (i + 1) + ")");
    }
    return ids;
}

/// What doesn't add up between a source's popups and the lists: popups in
/// no list, and listed names that aren't there.
export function mismatches(source) {
    const ids = popupIds(source);
    const listed = dialogs.concat(nextPr, Object.keys(notDialogs));
    return {
        unlisted: ids.filter(id => listed.indexOf(id) < 0),
        gone: listed.filter(id => ids.indexOf(id) < 0)
    };
}
