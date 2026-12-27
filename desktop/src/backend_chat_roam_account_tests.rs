// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! Roamed drafts go and come only with their own account's sign-in
//! (TASK-1153): between another account's sign-in and the restart, none of
//! the account before's drafts is sent, changed or deleted with the new
//! account's tokens, and a drafts list read for it isn't taken in for the
//! next.

use super::{draft_roams_as, drafts_list_to_use, my_mri, read_drafts_list};
use serde_json::json;
use teams_cli::identity::{AccountIdentity, AccountKind};
use teams_cli::test_support::{MockServer, signed_in_config};

const A: &str = "0000000a-0000-0000-0000-00000000000a";
const B: &str = "0000000b-0000-0000-0000-00000000000b";

fn work(oid: &str) -> AccountIdentity {
    AccountIdentity::work(oid, Some("t".into()), None, None)
}

/// The part of backend_chat.rs from `from` up to `to`.
fn body(from: &str, to: &str) -> &'static str {
    let src = include_str!("backend_chat.rs");
    let start = src.find(from).unwrap_or_else(|| panic!("{from} is there"));
    let len = src[start..]
        .find(to)
        .unwrap_or_else(|| panic!("{to} follows {from}"));
    &src[start..start + len]
}

fn at(body: &str, what: &str) -> usize {
    body.find(what).unwrap_or_else(|| panic!("{what} is there"))
}

#[test]
fn a_roamed_draft_goes_only_with_its_own_accounts_sign_in() {
    let a = work(A);
    let writer = format!("8:orgid:{A}");
    assert!(
        draft_roams_as(Some(&a), &writer, false),
        "A's draft, A signed in"
    );
    assert!(
        draft_roams_as(Some(&a), &writer.to_ascii_uppercase(), false),
        "the case aside"
    );
    // Nothing that can't be told goes: the draft stays as it is here.
    let untold = AccountIdentity {
        object_id: String::new(),
        ..a.clone()
    };
    assert!(
        !draft_roams_as(Some(&untold), &writer, false),
        "a sign-in that can't be told sends nothing"
    );
    assert!(
        !draft_roams_as(None, &writer, false),
        "no sign-in read: nothing goes"
    );
    assert!(
        !draft_roams_as(Some(&a), "", false),
        "the window's account not known yet: nothing goes"
    );
    let early = AccountIdentity {
        kind: AccountKind::Personal,
        mri: "8:live:.cid.ca2738c364862c6".into(),
        object_id: "00000000-0000-0000-0ca2-738c364862c6".into(),
        tenant_id: None,
        display_name: None,
        upn: None,
    };
    assert!(
        !draft_roams_as(Some(&early), "8:live:someone", false),
        "a personal account's Skype ID not told yet: nothing goes"
    );
    // Another account's sign-in, or the drafts sealed: nothing goes.
    assert!(
        !draft_roams_as(Some(&work(B)), &writer, false),
        "A's draft with B signed in"
    );
    assert!(!draft_roams_as(Some(&a), &writer, true), "sealed");
}

/// The check comes after every wait, last before the request, for a new
/// draft, a changed one and a delete alike.
#[test]
fn the_roam_asks_after_every_wait_last_before_the_request() {
    let f = body("pub(super) fn roam_draft(", "pub(super) fn apply_roamed(");
    assert!(
        at(f, "let writer = my_mri()") < at(f, "runtime().spawn("),
        "the writer is the window's account when the draft is saved"
    );
    let guard = "draft_roams_as(client.identity(), &writer, DRAFTS_SEALED)";
    assert_eq!(
        f.matches(guard).count(),
        1,
        "the roam asks whose sign-in it has"
    );
    let sleep = at(f, "tokio::time::sleep(");
    let turn = at(f, "busy.lock().await");
    let client = at(f, "TeamsClient::new().await?");
    let asked = at(f, guard);
    assert!(
        sleep < turn && turn < client && client < asked,
        "after every wait"
    );
    for request in [
        "api::drafts::delete(",
        "api::drafts::update(",
        "api::drafts::create(",
    ] {
        assert!(asked < at(f, request), "asked before {request}");
    }
}

/// A drafts list is read only with the window's account's sign-in, and
/// taken in only if that account is still the one signed in when it comes.
#[test]
fn a_drafts_list_is_read_and_taken_in_only_for_the_windows_account() {
    let f = body(
        "pub(super) fn sync_roamed_drafts(",
        "pub fn resolve_draft_conflict(",
    );
    assert!(
        at(f, "let reader = my_mri()") < at(f, "runtime().spawn("),
        "the reader is the window's account"
    );
    let read = "draft_roams_as(client.identity(), &reader, DRAFTS_SEALED)";
    assert!(
        f.contains(read) && at(f, "TeamsClient::new().await?") < at(f, read),
        "read only with the window's account's sign-in"
    );
    assert!(
        at(f, read) < at(f, "api::drafts::page("),
        "asked before it's read"
    );
    let taken = "if draft_roams_as(signed, &reader, DRAFTS_SEALED) {";
    assert!(
        f.contains(taken)
            && at(f, "Config::load()") < at(f, "let signed = stored")
            && at(f, "let signed = stored") < at(f, taken),
        "asked again, by the sign-in stored now, before it's taken in"
    );
    assert_eq!(
        f.matches("apply_roamed(").count(),
        1,
        "taken in at one place"
    );
    assert!(
        at(f, taken) < at(f, "this.apply_roamed(&page)"),
        "taken in only after it"
    );
}

/// A stand-in chat service with one scheduled message in its drafts list,
/// and the list.
fn with_a_list() -> (MockServer, serde_json::Value) {
    let server = MockServer::start();
    let page = json!({ "drafts": [{
        "id": "7", "content": "<p>at nine</p>", "draftType": "ScheduledDraft",
    }] });
    server.json(
        "GET",
        "https://amer.ng.msg.teams.microsoft.com/v1/users/ME/drafts",
        200,
        page.clone(),
    );
    (server, page)
}

fn signed_in(me: AccountIdentity) -> teams_cli::config::Config {
    let mut c = signed_in_config();
    c.set_identity(me);
    c
}

/// A drafts list is used only for the account it was asked for with
/// (TASK-1327): not once another one has signed in, or nobody is, by the
/// time it comes.
#[tokio::test]
async fn a_drafts_list_is_used_only_for_the_account_it_was_read_for() {
    let (server, page) = with_a_list();
    server.sign_in_with(signed_in(work(A)));
    let read = async || read_drafts_list().await.expect("the list is read");
    let (_, reader) = read().await;
    assert_eq!(reader, format!("8:orgid:{A}"), "the request's own account");
    let list = read().await;
    assert_eq!(
        drafts_list_to_use(Ok(list)),
        Some(page),
        "A still signed in"
    );

    let list = read().await;
    server.sign_in_with(signed_in(work(B)));
    assert_eq!(drafts_list_to_use(Ok(list)), None, "B signed in meanwhile");

    server.sign_in_with(signed_in(work(A)));
    let list = read().await;
    server.sign_in_with(teams_cli::config::Config::default());
    assert_eq!(drafts_list_to_use(Ok(list)), None, "signed out meanwhile");
    assert_eq!(drafts_list_to_use(Err(anyhow::anyhow!("offline"))), None);
}

/// A chat of the kept list can be open before the window knows its account
/// (my_mri): its scheduled messages come all the same (TASK-1327).
#[tokio::test]
async fn a_list_read_before_the_window_knows_its_account_is_used() {
    let (server, page) = with_a_list();
    server.sign_in_with(signed_in(work(A)));
    assert_eq!(my_mri(), None, "no overview yet");
    assert_eq!(drafts_list_to_use(read_drafts_list().await), Some(page));
}

/// A personal account is told by its cid while its Skype ID isn't known,
/// also when that comes while the list is on its way.
#[tokio::test]
async fn a_personal_accounts_list_is_used_before_and_after_its_skype_id_is_known() {
    let (server, page) = with_a_list();
    let early = AccountIdentity {
        kind: AccountKind::Personal,
        mri: "8:live:.cid.ca2738c364862c6".into(),
        object_id: "00000000-0000-0000-0ca2-738c364862c6".into(),
        tenant_id: None,
        display_name: None,
        upn: None,
    };
    server.sign_in_with(signed_in(early.clone()));
    let list = read_drafts_list().await;
    assert_eq!(drafts_list_to_use(list), Some(page.clone()), "still early");
    let list = read_drafts_list().await;
    server.sign_in_with(signed_in(early.with_skype_id("live:pat")));
    assert_eq!(drafts_list_to_use(list), Some(page), "told meanwhile");
}

/// Both readers of the scheduled messages take the list from
/// drafts_list_to_use, on the Qt thread, before anything is done with it;
/// nothing else in this file reads one but sync_roamed_drafts (above).
#[test]
fn every_reader_of_the_drafts_list_asks_whose_it_is() {
    for (from, to) in [
        (
            "pub(super) fn load_scheduled(",
            "pub(super) fn load_window_scheduled(",
        ),
        (
            "pub(super) fn load_window_scheduled(",
            "pub(super) fn return_gone_scheduled_edits(",
        ),
    ] {
        let f = body(from, to);
        let asked = at(f, "= drafts_list_to_use(read) else {");
        assert!(at(f, "read_drafts_list().await") < at(f, "qt.queue("));
        assert!(at(f, "qt.queue(") < asked, "{from} asks as it uses it");
        for used in [
            "apply_roamed(&page)",
            "scheduled_from(&page,",
            "return_gone_scheduled_edits(&page)",
            "show_window_scheduled(&list)",
        ] {
            assert!(asked < at(f, used), "{from} asks before {used}");
        }
    }
    assert_eq!(
        include_str!("backend_chat.rs")
            .matches("api::drafts::page(")
            .count(),
        2,
        "read_drafts_list and sync_roamed_drafts"
    );
}
