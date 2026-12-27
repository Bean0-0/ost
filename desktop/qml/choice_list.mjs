// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

// A dropdown's open list by keyboard (TASK-0857), as Fluent's Dropdown: Up
// and Down stop at the ends (a menu's go round), Home and End, Page Up and
// Page Down ten at a time, and letters typed go to the option they begin.
// `node --test desktop/tests/choice_list.test.mjs`.

/// Page Up's and Page Down's step.
const PAGE = 10;

/// The option (0 to `n` - 1) that `key` goes to from `at` (-1: none yet), or
/// -1 if the key doesn't move in a list.
export function move(key, at, n) {
    if (n <= 0) return -1;
    const last = n - 1;
    switch (key) {
    case Qt.Key_Down: return Math.min(at + 1, last);
    case Qt.Key_Up: return at < 0 ? last : Math.max(at - 1, 0);
    case Qt.Key_Home: return 0;
    case Qt.Key_End: return last;
    case Qt.Key_PageDown: return Math.min(Math.max(at, 0) + PAGE, last);
    case Qt.Key_PageUp: return Math.max(at - PAGE, 0);
    default: return -1;
    }
}

/// The character a key event types, or "" (a shortcut, a key with no letter,
/// and Space, which picks).
export function letter(e) {
    if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return "";
    return e.text.length === 1 && e.text > " " && e.text !== "\x7f" ? e.text : "";
}

/// The option that begins with `typed`, from `at` on and round to the start:
/// one letter, or the same one again and again, goes on to the next that
/// begins with it. -1: none.
export function typedTo(labels, at, typed) {
    const n = labels.length;
    const text = typed.toLowerCase();
    if (!n || !text) return -1;
    const find = (what, from) => {
        for (let i = 0; i < n; i++) {
            const k = (from + i) % n;
            if (String(labels[k]).toLowerCase().startsWith(what)) return k;
        }
        return -1;
    };
    const here = Math.max(at, 0);
    if (text.length > 1) {
        const whole = find(text, here);
        if (whole >= 0) return whole;
    }
    const same = [...text].every(c => c === text[0]);
    return same ? find(text[0], at < 0 ? 0 : here + 1) : -1;
}
