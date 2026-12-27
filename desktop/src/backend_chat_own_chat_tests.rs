// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! What is done to a group chat (its name, its people) goes to the chat
//! its view names, never to the one open in the main window: a chat's own
//! window mostly shows another. The QML side, which names it:
//! desktop/tests/tst_chat_window_own_chat.qml.

use super::ChatRust;

const OPEN: &str = "19:0123456789abcdef0123456789abcdef@thread.v2";
const OTHER: &str = "19:fedcba9876543210fedcba9876543210@thread.v2";

/// The method `name` in backend_chat.rs, its signature included.
fn method(name: &str) -> &'static str {
    let src = include_str!("backend_chat.rs");
    let at = ["    pub fn ", "    pub(super) fn "]
        .iter()
        .find_map(|p| src.find(&format!("{p}{name}(")))
        .unwrap_or_else(|| panic!("no fn {name} in backend_chat.rs"));
    let b = &src[at..];
    &b[..b.find("\n    }\n").unwrap()]
}

/// Only the open chat is the open one: another chat's new name isn't shown
/// in its header, nor is its roster loaded again for another's. No chat is
/// never "the open one", with none open either.
#[test]
fn another_chat_is_not_the_open_one() {
    let shown = ChatRust::showing_for_tests(OPEN);
    assert!(shown.is_open(OPEN));
    assert!(!shown.is_open(OTHER));
    assert!(!shown.is_open(""));
    let none = ChatRust::showing_for_tests("");
    assert!(!none.is_open(""));
    assert!(!none.is_open(OTHER));
}

/// Each call takes its chat from its caller, does nothing without one, and
/// sends that one to Teams.
#[test]
fn a_chats_name_and_people_are_changed_in_the_chat_named() {
    for (name, sent) in [
        ("rename_chat", "set_chat_topic(&client, &chat_id, "),
        ("add_chat_members", "add_chat_members(&client, &chat_id, "),
        (
            "remove_chat_member",
            "remove_chat_member(&client, &chat_id, ",
        ),
    ] {
        let m = method(name);
        assert!(m.contains("chat_id: &QString"), "{name} is told its chat");
        assert!(
            m.contains("let chat_id = chat_id.to_string();"),
            "{name} uses it"
        );
        assert!(m.contains("chat_id.is_empty()"), "{name} without one");
        assert!(m.contains(sent), "{name} sends it");
        assert!(!m.contains("current_chat_id"), "{name}: the open chat");
    }
}

/// What the main window shows of its own chat follows only a change to it.
#[test]
fn only_the_open_chat_shows_the_change() {
    let rename = method("rename_chat");
    let shown = rename.find("if self.rust().is_open(&chat_id) {").unwrap();
    assert_eq!(rename.matches("set_current_chat_name(").count(), 1);
    assert!(rename.find("set_current_chat_name(").unwrap() > shown);
    let roster = method("roster_changed");
    let shown = roster.find("if self.rust().is_open(chat_id) {").unwrap();
    assert!(roster.find("load_chat_members()").unwrap() > shown);
    for name in ["add_chat_members", "remove_chat_member"] {
        let m = method(name);
        assert!(m.contains("roster_changed(&chat_id)"), "{name}");
        assert!(!m.contains("load_chat_members()"), "{name}");
    }
}
