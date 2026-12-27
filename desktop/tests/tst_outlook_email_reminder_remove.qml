// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import QtTest
import com.ost.desktop
import "../qml" as Ost

// The event form's Email reminder dialog (OutlookEmailReminder.qml): a
// reminder removed above the one being edited leaves Save on the one edited,
// never writing it over the reminder after it.
Item {
    id: top
    width: 800
    height: 700

    Ost.Theme { id: theme }
    Backend { id: backend }
    Component.onCompleted: Backends.core = backend

    Ost.OutlookEmailReminder {
        id: dialog
        meeting: true
        eventStart: new Date(new Date().getFullYear() + 1, 2, 10, 10, 0)
        onSaved: list => t.saves.push(list.map(r => r.offset + " " + r.message))
    }

    TestCase {
        id: t
        name: "OutlookEmailReminderRemove"
        when: windowShown
        property var saves: []

        function test_removing_one_above_the_one_edited_saves_the_one_edited() {
            dialog.openFor([5, 60, 120].map(o => ({ id: "", offset: o, message: "m" + o, sendOption: "User" })))
            tryVerify(() => dialog.opened)
            dialog.edit(1)
            dialog.removeRow(0)
            compare(saves[saves.length - 1], ["60 m60", "120 m120"], "5 removed")
            dialog.saveRow()
            compare(saves[saves.length - 1], ["60 m60", "120 m120"], "the one edited is saved over itself, 120 kept")
        }
    }
}
