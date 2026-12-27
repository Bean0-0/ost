// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

// A notification's conversation in a window of its own (Settings ▸ General ▸
// Opening content: New window): a channel in a channel's window, not in a
// chat's, which can't load it nor send to it. The test runs Main.qml's own
// functions (their source, taken from the file) against a stand-in window.
// `node --test desktop/tests/`.
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const MAIN = readFileSync(new URL("../qml/Main.qml", import.meta.url), "utf8");

// Main.qml's window with its teams list's channels (`listed`), and what a
// notification's conversation opened.
function mainWindow(listed) {
    const did = [];
    const chatBackend = { selectChat: (id, name) => did.push(["main", id, name]) };
    const w = {
        openChannelWindow: id => (listed.includes(id) ? (did.push(["channel", id]), { id }) : null),
        openChatWindow: (id, name) => (did.push(["chat", id, name]), { id }),
    };
    for (const f of ["showChatView", "show", "raise", "requestActivate"]) w[f] = () => did.push([f]);
    const at = MAIN.indexOf("    function openNotifiedInWindow(thread, name) {");
    if (at >= 0)
        w.openNotifiedInWindow = new Function("window", "chatBackend", "thread", "name",
            MAIN.slice(MAIN.indexOf("{", at) + 1, MAIN.indexOf("\n    }\n", at))).bind(null, w, chatBackend);
    const asked = /function onOpenChatWindowRequested\(id, name\) \{(.*?)\} \}\n/.exec(MAIN);
    assert.ok(asked, "onOpenChatWindowRequested not found");
    return { notified: new Function("window", "id", "name", asked[1]).bind(null, w), did };
}

const CHANNEL = "19:c@thread.tacv2", CHAT = "19:g@thread.v2";

test("a channel's notification opens the channel's window, a chat's the chat's", () => {
    for (const [id, want] of [[CHANNEL, "channel"], [CHAT, "chat"]]) {
        const { notified, did } = mainWindow([CHANNEL]);
        notified(id, "Name");
        assert.deepEqual(did.map(d => d.slice(0, 2)), [[want, id]]);
    }
});

test("a channel whose team isn't listed yet shows in the main window", () => {
    const { notified, did } = mainWindow([]);
    notified(CHANNEL, "Team > General");
    assert.deepEqual(did, [["showChatView"], ["main", CHANNEL, "Team > General"], ["show"], ["raise"], ["requestActivate"]]);
});

test("a thread that names its post opens its channel", () => {
    for (const listed of [[CHANNEL], []]) {
        const { notified, did } = mainWindow(listed);
        notified(CHANNEL + ";messageid=1797900000001", "Name");
        assert.deepEqual(did.find(d => d.length > 1).slice(0, 2), [listed.length ? "channel" : "main", CHANNEL]);
        assert.ok(!did.some(d => d[0] === "chat"));
    }
});
