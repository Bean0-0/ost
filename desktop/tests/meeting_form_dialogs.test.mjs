// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

// The meeting form's popups against the table test's lists
// (meeting_form_dialogs.mjs, TASK-0857.03): a popup added to MeetingForm.qml
// that is in no list is red, and so is a listed one that's gone.
// `node --test desktop/tests/`.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { mismatches, popupIds, dialogs, nextPr, notDialogs, pressedElsewhere } from "./meeting_form_dialogs.mjs";

const form = readFileSync(new URL("../qml/MeetingForm.qml", import.meta.url), "utf8");

test("every popup of the meeting form is in one list", () => {
    const m = mismatches(form);
    assert.deepEqual(m.unlisted, [], "popups in no list (a dialog: into `dialogs` and the table test)");
    assert.deepEqual(m.gone, [], "listed but not in MeetingForm.qml");
});

test("no popup is in two lists", () => {
    const all = dialogs.concat(nextPr, Object.keys(notDialogs));
    assert.deepEqual(all.filter((id, i) => all.indexOf(id) !== i), []);
});

test("a new dialog missing from the lists is red", () => {
    const more = form + "\n    Popup {\n        id: brandNewDialog\n        modal: true\n    }\n";
    assert.ok(mismatches(more).unlisted.includes("brandNewDialog"), "the new popup is reported");
    // (One declared on a single line too.)
    const oneLine = form + "\n    DiscardEventDialog { id: secondDiscard }\n";
    assert.ok(mismatches(oneLine).unlisted.includes("secondDiscard"), "the one-line one too");
});

test("the count: 50 popups today", () => {
    assert.equal(popupIds(form).length, 50);
});

test("every test named in pressedElsewhere exists", () => {
    const missing = pressedElsewhere.filter(e => {
        const [file, fn] = e.test.split(" ");
        const src = readFileSync(new URL(file, import.meta.url), "utf8");
        return !src.includes(`function ${fn}(`);
    });
    assert.deepEqual(missing.map(e => e.test), []);
});
