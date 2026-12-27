// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

import assert from "node:assert/strict";
import { test } from "node:test";

const Qt = {
    Key_Down: 1, Key_Up: 2, Key_Home: 3, Key_End: 4, Key_PageDown: 5, Key_PageUp: 6, Key_Left: 7,
    ControlModifier: 1, AltModifier: 2, MetaModifier: 4, ShiftModifier: 8,
};
globalThis.Qt = Qt;
const { move, letter, typedTo } = await import("../qml/choice_list.mjs");

test("the arrows stop at the ends", () => {
    assert.equal(move(Qt.Key_Down, 0, 3), 1);
    assert.equal(move(Qt.Key_Down, 2, 3), 2);
    assert.equal(move(Qt.Key_Up, 1, 3), 0);
    assert.equal(move(Qt.Key_Up, 0, 3), 0);
});

test("with no option chosen Down goes to the first and Up to the last", () => {
    assert.equal(move(Qt.Key_Down, -1, 3), 0);
    assert.equal(move(Qt.Key_Up, -1, 3), 2);
});

test("Home, End and the page keys", () => {
    assert.equal(move(Qt.Key_Home, 7, 30), 0);
    assert.equal(move(Qt.Key_End, 7, 30), 29);
    assert.equal(move(Qt.Key_PageDown, 7, 30), 17);
    assert.equal(move(Qt.Key_PageDown, 25, 30), 29);
    assert.equal(move(Qt.Key_PageUp, 17, 30), 7);
    assert.equal(move(Qt.Key_PageUp, 7, 30), 0);
});

test("other keys and an empty list move nothing", () => {
    assert.equal(move(Qt.Key_Left, 1, 3), -1);
    assert.equal(move(Qt.Key_Down, 0, 0), -1);
});

test("a letter is typed text without a shortcut's modifier", () => {
    assert.equal(letter({ text: "b", modifiers: 0 }), "b");
    assert.equal(letter({ text: "B", modifiers: Qt.ShiftModifier }), "B");
    assert.equal(letter({ text: "b", modifiers: Qt.ControlModifier }), "");
    assert.equal(letter({ text: " ", modifiers: 0 }), "");
    assert.equal(letter({ text: "\x7f", modifiers: 0 }), "");
    assert.equal(letter({ text: "\t", modifiers: 0 }), "");
    assert.equal(letter({ text: "", modifiers: 0 }), "");
});

test("a letter goes to the next option that begins with it, and round", () => {
    const names = ["Danish", "Dutch", "English", "Finnish"];
    assert.equal(typedTo(names, 2, "d"), 0);
    assert.equal(typedTo(names, 0, "d"), 1);
    assert.equal(typedTo(names, 0, "dd"), 1);
    assert.equal(typedTo(names, 1, "D"), 0);
    assert.equal(typedTo(names, -1, "d"), 0);
    assert.equal(typedTo(names, 0, "x"), -1);
});

test("more letters go to the option that begins with them all, the one here included", () => {
    const names = ["Danish", "Dutch", "English", "Finnish"];
    assert.equal(typedTo(names, 0, "du"), 1);
    assert.equal(typedTo(names, 1, "du"), 1);
    assert.equal(typedTo(names, 0, "dx"), -1);
    assert.equal(typedTo(["Aaron", "Abel"], 1, "aa"), 0);
    assert.equal(typedTo([], 0, "a"), -1);
});
