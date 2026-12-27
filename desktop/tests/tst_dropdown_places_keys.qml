// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import QtQuick
import com.ost.desktop
import "../qml" as Ost

// The shared Dropdown by keyboard where it's used (TASK-0857): a call's side
// pane (Caption styles) and a call's dialog that Esc closes (Start recording,
// with its long list of languages). Manage notifications and Meeting options
// have it in their own tests; what the list does is tst_dropdown_keys.qml's.
Item {
    id: top
    width: 900
    height: 700

    Ost.Theme { id: theme }
    Backend { id: backend; mockReturns: ({ regionalFormatsJson: "{}", setting: "" }) }
    Item { id: opener; focus: true }

    property var styled: []
    property int escapes: 0
    Shortcut { sequence: "Escape"; enabled: pane.visible; onActivated: top.escapes++ }
    Ost.CaptionStylesPane {
        id: pane
        visible: false
        width: 360; height: 560
        styles: ({ fontSize: "Medium" })
        onChanged: s => top.styled.push(s)
    }
    Ost.RecordStartDialog { id: record }

    KeyTestCase {
        id: walk
        name: "DropdownPlacesKeys"
        scene: top

        function tabTo(name) {
            for (let i = 0; i < 40; i++) {
                keyClick(Qt.Key_Tab)
                if (focusName() === name) { on(name); return }
            }
            fail("Tab never comes to \"" + name + "\"")
        }

        function test_a_calls_side_pane() {
            pane.visible = true
            opener.forceActiveFocus()
            tabTo("Font size")
            compare(focused().Accessible.description, "Medium")
            keyClick(Qt.Key_Down)
            on("Medium")
            keyClick(Qt.Key_Down)
            on("Large")
            keyClick(Qt.Key_Escape)
            on("Font size")
            compare(top.escapes, 0, "the window's Escape wasn't asked")
            compare(top.styled.length, 0)
            keyClick(Qt.Key_Return)
            keyClick(Qt.Key_End)
            on("Extra large")
            keyClick(Qt.Key_Return)
            on("Font size")
            compare(top.styled.length, 1)
            compare(top.styled[0].fontSize, "Larger")
            keyClick(Qt.Key_Tab)
            on("Caption window height")
            pane.visible = false
        }

        function test_a_calls_dialog() {
            opener.forceActiveFocus()
            record.mode = "recordingAndTranscription"
            record.language = "en-us"
            record.audioOnly = false
            record.open()
            tryCompare(record, "opened", true)
            tabTo("Spoken language")
            keyClick(Qt.Key_Space)
            on("English (US)", "the current one, first in the list")
            keyClick(Qt.Key_F)
            on("Filipino (Philippines)")
            keyClick(Qt.Key_R)
            on("French (Canada)", "the letters together")
            keyClick(Qt.Key_Escape)
            on("Spoken language")
            verify(record.opened, "Esc closes the list, not the dialog")
            compare(record.language, "en-us")
            keyClick(Qt.Key_Space)
            keyClick(Qt.Key_G)
            on("German (Germany)")
            keyClick(Qt.Key_Return)
            on("Spoken language")
            compare(record.language, "de-de")
            compare(focused().Accessible.description, "German (Germany)")
            keyClick(Qt.Key_Escape)
            tryVerify(() => !record.visible, 1000, "with no list open Esc closes the dialog")
        }
    }
}
