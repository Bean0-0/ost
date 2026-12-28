// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

use super::super::roam_step::{TakenIn, take_in};
use super::super::*;
use super::{Save, connected, connection, is_there, left_here, send, to_send_again};
use std::cell::RefCell;
use teams_cli::identity::AccountIdentity;
use teams_cli::test_support::{MockServer, Reply, Request, signed_in_config};

const CHAT: &str = "19:left-here@thread.v2";
/// The draft in that chat's own window (TASK-1112).
const WIN: &str = "19:left-here@thread.v2;window";
const DRAFTS: &str = "https://amer.ng.msg.teams.microsoft.com/v1/users/ME/drafts";
const A: &str = "0000000a-0000-0000-0000-00000000000a";
const B: &str = "0000000b-0000-0000-0000-00000000000b";

/// The drafts service with `oid` signed in.
fn service(oid: &str) -> MockServer {
    let server = MockServer::start();
    sign_in(&server, oid);
    server
}

fn sign_in(server: &MockServer, oid: &str) {
    let mut c = signed_in_config();
    c.set_identity(AccountIdentity::work(oid, Some("t".into()), None, None));
    server.sign_in_with(c);
}

/// Made there as `id`.
fn made(id: &str) -> Reply {
    Reply::status(201).header("location", &format!("{DRAFTS}/{id}"))
}

/// What the service was asked, in order: the method and the draft's id.
fn asked(server: &MockServer) -> Vec<String> {
    let one = |r: Request| {
        let id = r.path().rsplit('/').next().unwrap_or_default().to_string();
        format!("{} {id}", r.method).replace(" drafts", "")
    };
    server.requests_to(DRAFTS).into_iter().map(one).collect()
}

/// A's draft "mine" of 50, as its save sends it.
fn save() -> Save {
    Save {
        chat: CHAT.into(),
        client_message_id: "348".into(),
        form: Some(("<p>mine</p>".into(), String::new())),
        display_name: "OST Test 1".into(),
        edited_ms: 50,
    }
}

fn delete() -> Save {
    Save {
        form: None,
        ..save()
    }
}

/// Only A's sign-in.
fn as_a(me: Option<&AccountIdentity>) -> bool {
    chat::draft_roams_as(me, &format!("8:orgid:{A}"), false)
}

/// `save` sent, no wait taken: its answer and the seconds it would have
/// waited.
async fn sent(
    save: &Save,
    id: Option<&str>,
    unsure: &mut Option<String>,
) -> (anyhow::Result<Option<String>>, Vec<u64>) {
    let waits = RefCell::new(Vec::new());
    let done = send(save, id, unsure, as_a, |w| {
        waits.borrow_mut().push(w.as_secs());
        std::future::ready(true)
    })
    .await;
    (done, waits.into_inner())
}

/// A draft here, last changed at `time`, in step with the service at
/// `synced` as `id` ("": not there yet).
fn draft(time: u64, id: &str, synced: u64) -> Draft {
    Draft {
        text: "mine".into(),
        html: "<p>mine</p>".into(),
        time,
        roam: Some(RoamState {
            id: id.into(),
            client_message_id: "348".into(),
            synced,
            ..Default::default()
        }),
        ..Default::default()
    }
}

fn only(d: Draft) -> HashMap<String, Draft> {
    HashMap::from([(CHAT.to_string(), d)])
}

/// Which drafts aren't at Teams as they are here is known by what is kept
/// with them, so after a restart too.
#[test]
fn a_draft_left_here_is_known_after_a_restart() {
    let never = Draft {
        roam: None,
        ..draft(50, "", 0)
    };
    let fields = Draft {
        text: String::new(),
        html: String::new(),
        post: Some(json!({ "subject": "Plans" })),
        ..draft(50, "", 0)
    };
    for (name, d, left) in [
        ("its first save failed", draft(50, "", 0), true),
        ("a change of it failed", draft(50, "7", 45), true),
        ("in step", draft(50, "7", 55), false),
        ("in step in the same moment", draft(50, "7", 50), false),
        ("never to roam (Teams' switch off)", never, false),
        ("a post's fields alone", fields, false),
    ] {
        assert_eq!(left_here(&d), left, "{name}");
        let kept = serde_json::to_string(&only(d)).unwrap();
        let read: HashMap<String, Draft> = serde_json::from_str(&kept).unwrap();
        assert_eq!(left_here(&read[CHAT]), left, "{name}, read again");
    }
}

/// An edit made while a save of the text before was on its way isn't there
/// with it: should its own save fail, it is still known to be left.
#[test]
fn a_change_during_a_save_is_still_to_go() {
    let mut d = draft(50, "", 0);
    is_there(&mut d, "7".into(), 50, 80);
    assert!(!left_here(&d));
    let place = d.roam.clone().unwrap();
    assert_eq!((place.id.as_str(), place.synced), ("7", 80));
    d.time = 90;
    is_there(&mut d, "7".into(), 85, 95);
    assert!(left_here(&d));
}

/// What goes again after a drafts list: each draft left here, the oldest
/// first, once in a connection.
#[test]
fn what_is_left_goes_once_in_a_connection() {
    let offered = Draft {
        conflict: Some(RemoteDraft::default()),
        ..draft(50, "", 0)
    };
    let all = HashMap::from([
        ("19:late@thread.v2".to_string(), draft(70, "", 0)),
        ("19:early@thread.v2".to_string(), draft(60, "7", 45)),
        ("19:there@thread.v2".to_string(), draft(50, "8", 55)),
        ("19:asks@thread.v2".to_string(), offered),
        ("19:busy@thread.v2".to_string(), draft(50, "", 0)),
        // (In its own window; the main window's is the one that roams.)
        ("19:late@thread.v2;window".to_string(), draft(40, "", 0)),
        ("19:own@thread.v2;window".to_string(), draft(80, "", 0)),
    ]);
    let mut slots = HashMap::new();
    let busy = |slots: &mut HashMap<String, RoamSlot>, pending| {
        let slot = slots.entry("19:busy@thread.v2".to_string()).or_default();
        slot.pending = pending;
    };
    busy(&mut slots, true);
    let first = [
        "19:early@thread.v2",
        "19:late@thread.v2",
        "19:own@thread.v2;window",
    ];
    assert_eq!(to_send_again(&all, &mut slots, 1), first);
    assert!(to_send_again(&all, &mut slots, 1).is_empty(), "once");
    // The one whose own save failed since, with the next list.
    busy(&mut slots, false);
    assert_eq!(to_send_again(&all, &mut slots, 1), ["19:busy@thread.v2"]);
    // Connected again: all of them.
    assert_eq!(to_send_again(&all, &mut slots, 2).len(), 4);
    let before = connection();
    connected();
    assert!(connection() > before);
}

#[tokio::test]
async fn a_save_is_tried_again_as_teams_tries_it() {
    for (statuses, waits, requests, done) in [
        (vec![500, 503, 429], vec![1, 2, 4], 4, true),
        (vec![500; 5], vec![1, 2, 4, 8], 5, false),
        (vec![502; 4], vec![1, 2, 4], 4, false),
        (vec![403], vec![], 1, false),
    ] {
        let server = service(A);
        let replies = statuses.iter().map(|s| Reply::status(*s));
        let replies = replies.chain([Reply::status(200)]).collect();
        server.sequence("PUT", DRAFTS, replies);
        let (r, waited) = sent(&save(), Some("7"), &mut None).await;
        assert_eq!(r.is_ok(), done, "{statuses:?}");
        assert_eq!(waited, waits, "{statuses:?}");
        assert_eq!(asked(&server), vec!["PUT 7"; requests], "{statuses:?}");
    }
    // The wait says no (a newer save, a sign-out): no further try.
    let server = service(A);
    server.on("PUT", DRAFTS, |_| Reply::status(500));
    let no = |_| std::future::ready(false);
    let r = send(&save(), Some("7"), &mut None, as_a, no).await;
    assert!(r.is_err());
    assert_eq!(asked(&server), ["PUT 7"]);
}

/// Every try asks whose sign-in it has: once another account has signed in,
/// or the window's isn't known yet, nothing goes.
#[tokio::test]
async fn no_try_goes_with_another_accounts_sign_in() {
    let server = service(A);
    server.on("PUT", DRAFTS, |_| Reply::status(500));
    let mut waits = 0;
    let r = send(&save(), Some("7"), &mut None, as_a, |_| {
        waits += 1;
        sign_in(&server, B);
        std::future::ready(true)
    })
    .await;
    assert!(r.unwrap_err().to_string().contains(chat::DRAFTS_LEFT_ALONE));
    assert_eq!(asked(&server), ["PUT 7"], "A's alone");
    assert_eq!(waits, 1, "and it isn't tried again");

    // The window's account not known: left, then gone once it is.
    let server = service(A);
    server.on("POST", DRAFTS, |_| made("7"));
    let unknown = |me: Option<&AccountIdentity>| chat::draft_roams_as(me, "", false);
    let mut unsure = None;
    let yes = |_| std::future::ready(true);
    let r = send(&save(), None, &mut unsure, unknown, yes).await;
    assert!(r.is_err());
    assert!(asked(&server).is_empty() && unsure.is_none());
    let (r, _) = sent(&save(), None, &mut unsure).await;
    assert_eq!(r.unwrap().as_deref(), Some("7"));
    assert_eq!(asked(&server), ["POST"]);

    // Nor is what may be there looked for with it, or a delete made.
    let server = service(B);
    let mut unsure = Some("348".into());
    assert!(sent(&save(), None, &mut unsure).await.0.is_err());
    assert!(sent(&delete(), Some("7"), &mut None).await.0.is_err());
    assert!(asked(&server).is_empty());
}

/// The drafts list with the draft "348" in it as `id`.
fn listed(id: &str) -> serde_json::Value {
    json!({ "drafts": [{
        "clientmessageid": "348", "content": "<p>before</p>", "id": id,
        "draftType": "RegularDraft", "innerThreadId": CHAT, "version": "60",
        "properties": { "timestamp": "49" },
    }] })
}

/// A new draft whose save had no answer may be there: it is looked for, so
/// it is changed or deleted there, never made twice.
#[tokio::test]
async fn a_draft_whose_first_save_had_no_answer_is_never_made_twice() {
    // There: the same save's next try changes it.
    let server = service(A);
    server.on("POST", DRAFTS, |_| Reply::hang_up());
    server.json("GET", DRAFTS, 200, listed("7"));
    server.on("PUT", DRAFTS, |_| Reply::status(200));
    let mut unsure = None;
    let (r, _) = sent(&save(), None, &mut unsure).await;
    assert_eq!(r.unwrap().as_deref(), Some("7"));
    assert_eq!(asked(&server), ["POST", "GET", "PUT 7"]);
    assert_eq!(unsure, None);

    // Not there: made then, once.
    let server = service(A);
    server.sequence("POST", DRAFTS, vec![Reply::status(500), made("9")]);
    server.json("GET", DRAFTS, 200, json!({ "drafts": [] }));
    let (r, _) = sent(&save(), None, &mut None).await;
    assert_eq!(r.unwrap().as_deref(), Some("9"));
    assert_eq!(asked(&server), ["POST", "GET", "POST"]);

    // No try got an answer: the chat's next save, or its delete, looks.
    for (next, then) in [(save(), "PUT 7"), (delete(), "DELETE 7")] {
        let server = service(A);
        server.on("POST", DRAFTS, |_| Reply::hang_up());
        server.on("GET", DRAFTS, |_| Reply::hang_up());
        let mut unsure = None;
        assert!(sent(&save(), None, &mut unsure).await.0.is_err());
        assert_eq!(unsure.as_deref(), Some("348"));
        assert_eq!(asked(&server), ["POST", "GET", "GET"]);
        let server = service(A);
        server.json("GET", DRAFTS, 200, listed("7"));
        server.on("PUT", DRAFTS, |_| Reply::status(200));
        server.on("DELETE", DRAFTS, |_| Reply::status(200));
        assert!(sent(&next, None, &mut unsure).await.0.is_ok());
        assert_eq!(asked(&server), ["GET", then]);
        assert_eq!(unsure, None);
    }

    // One that was refused, or reached nobody, isn't there.
    let server = service(A);
    server.on("POST", DRAFTS, |_| Reply::status(403));
    let mut unsure = None;
    assert!(sent(&save(), None, &mut unsure).await.0.is_err());
    server.go_offline();
    assert!(sent(&save(), None, &mut unsure).await.0.is_err());
    assert_eq!(unsure, None);
}

/// One that is gone there under its id is made anew.
#[tokio::test]
async fn a_draft_gone_there_is_made_anew() {
    let server = service(A);
    server.on("PUT", DRAFTS, |_| Reply::status(404));
    server.on("POST", DRAFTS, |_| made("9"));
    let (r, waits) = sent(&save(), Some("7"), &mut None).await;
    assert_eq!(r.unwrap().as_deref(), Some("9"));
    assert_eq!(asked(&server), ["PUT 7", "POST"]);
    assert!(waits.is_empty());
    let made = server.requests_to(DRAFTS).pop().unwrap().json();
    assert!(made["message"].get("id").is_none(), "{made}");
}

/// Offline and back: the draft typed meanwhile is left, stays so over a
/// restart, and goes once as the edit it was: over this device's own older
/// text there, and never over a newer one of the phone's.
#[tokio::test]
async fn a_draft_typed_offline_goes_once_when_connected_again() {
    let server = service(A);
    server.go_offline();
    let (r, waits) = sent(&save(), Some("7"), &mut None).await;
    assert!(r.is_err());
    assert_eq!(waits, [1, 2]);
    let kept = serde_json::to_string(&only(draft(50, "7", 45))).unwrap();
    let all: HashMap<String, Draft> = serde_json::from_str(&kept).unwrap();

    // The phone changed it before this edit: this one goes, once.
    let (mut here, mut slots) = (all.clone(), placed());
    assert!(read(&mut here, &mut slots, &changed_there(49)).placed);
    assert_eq!(to_send_again(&here, &mut slots, 2), [CHAT]);
    let server = service(A);
    server.on("PUT", DRAFTS, |_| Reply::status(200));
    let (r, _) = sent(&save(), Some("7"), &mut None).await;
    let went = server.requests_to(DRAFTS).remove(0).json();
    assert_eq!(went["message"]["properties"]["timestamp"], "50");
    is_there(here.get_mut(CHAT).unwrap(), r.unwrap().unwrap(), 50, 90);
    assert!(
        to_send_again(&here, &mut slots, 3).is_empty(),
        "it is there"
    );

    // After it: that one is offered, and this one waits for the answer.
    let (mut here, mut slots) = (all, placed());
    let taken = read(&mut here, &mut slots, &changed_there(51));
    assert_eq!(taken.arrived.as_deref(), Some(CHAT));
    assert_eq!(here[CHAT].text, "mine");
    assert!(here[CHAT].conflict.is_some());
    assert!(to_send_again(&here, &mut slots, 2).is_empty());
}

/// The slots with the chat's draft there as "7".
fn placed() -> HashMap<String, RoamSlot> {
    let slot = RoamSlot {
        id: Some("7".into()),
        ..Default::default()
    };
    HashMap::from([(CHAT.to_string(), slot)])
}

/// A drafts list with "7" changed on the phone at `edited`, and one with it
/// sent or cleared there.
fn changed_there(edited: u64) -> serde_json::Value {
    let mut page = listed("7");
    page["drafts"][0]["properties"]["timestamp"] = json!(edited.to_string());
    page
}

fn deleted_there() -> serde_json::Value {
    let mut page = listed("7");
    page["drafts"][0]["content"] = json!("");
    page
}

/// The drafts list `page` taken in at 100, as apply_roamed does.
fn read(
    all: &mut HashMap<String, Draft>,
    slots: &mut HashMap<String, RoamSlot>,
    page: &serde_json::Value,
) -> TakenIn {
    let list = drafts_read(page, slots);
    let slot = slots.entry(CHAT.to_string()).or_default();
    let view = |r: &api::drafts::Roamed| {
        Some(RemoteDraft {
            id: r.id.clone(),
            text: "theirs".into(),
            time: r.time_ms as u64,
            ..Default::default()
        })
    };
    take_in(all, slot, CHAT, &list, view, 100)
}

/// Sent or cleared on the phone while it was changed here: it stays here and
/// doesn't come back there by itself, after a restart either, until it is
/// changed again. One not changed here goes with it.
#[test]
fn a_draft_deleted_there_goes_again_only_once_changed() {
    let (mut all, mut slots) = (only(draft(50, "7", 45)), placed());
    let taken = read(&mut all, &mut slots, &deleted_there());
    assert!(taken.placed && taken.arrived.is_none(), "{taken:?}");
    assert_eq!(all[CHAT].text, "mine");
    assert!(to_send_again(&all, &mut slots, 1).is_empty());

    // The next start, with the same list.
    let kept = serde_json::to_string(&all).unwrap();
    let mut all: HashMap<String, Draft> = serde_json::from_str(&kept).unwrap();
    let mut slots = HashMap::new();
    assert!(places_at_start(&all, Vec::new(), &mut slots).is_empty());
    assert_eq!(
        read(&mut all, &mut slots, &deleted_there()),
        TakenIn::default()
    );
    assert_eq!(all[CHAT].text, "mine");
    assert!(to_send_again(&all, &mut slots, 2).is_empty());

    // Changed again, its save failed: it is a draft of its own that is left.
    let old = all.remove(CHAT).unwrap();
    let mut new = chat::saved_draft(old, "more".into(), "<p>more</p>".into(), Vec::new(), 110);
    assert!(new.roam.is_none(), "with a client message id of its own");
    new.roam = Some(RoamState::default());
    all.insert(CHAT.into(), new);
    assert_eq!(to_send_again(&all, &mut slots, 2), [CHAT]);

    let (mut all, mut slots) = (only(draft(40, "7", 45)), placed());
    let taken = read(&mut all, &mut slots, &deleted_there());
    assert_eq!(taken.arrived.as_deref(), Some(CHAT));
    assert!(all.is_empty());
}

/// A chat with a window of its own has two boxes, and one of their drafts is
/// the one at Teams. The phone's is offered in that one's box.
#[test]
fn the_phones_draft_is_offered_in_the_box_whose_draft_roams() {
    let theirs = changed_there(51);
    // The window's, while the main window has none.
    let mut all = HashMap::from([(WIN.to_string(), draft(50, "7", 45))]);
    let taken = read(&mut all, &mut placed(), &theirs);
    assert_eq!(taken.arrived.as_deref(), Some(WIN));
    assert_eq!(all.len(), 1);
    assert!(all[WIN].conflict.is_some());
    // Else the main window's, and the window's own knows nothing of it.
    let own = Draft {
        roam: None,
        ..draft(50, "", 0)
    };
    let mut all = HashMap::from([
        (CHAT.to_string(), draft(50, "7", 45)),
        (WIN.to_string(), own.clone()),
    ]);
    let taken = read(&mut all, &mut placed(), &theirs);
    assert_eq!(taken.arrived.as_deref(), Some(CHAT));
    assert!(all[CHAT].conflict.is_some());
    assert_eq!(all[WIN], own);
}

/// Sent or cleared on the phone: only the box whose draft that was is told.
/// What is written in the chat's other box stays, and stays unsent.
#[test]
fn a_delete_there_leaves_the_other_box_alone() {
    let own = Draft {
        roam: None,
        ..draft(50, "", 0)
    };
    // (The main window's not changed here, and changed here.)
    for (time, stays) in [(40, false), (50, true)] {
        let mut slots = placed();
        let mut all = HashMap::from([
            (CHAT.to_string(), draft(time, "7", 45)),
            (WIN.to_string(), own.clone()),
        ]);
        read(&mut all, &mut slots, &deleted_there());
        assert_eq!(all.contains_key(CHAT), stays, "{time}");
        assert_eq!(all[WIN], own, "{time}");
        // The same list again finds the window's now: not its draft either.
        read(&mut all, &mut slots, &deleted_there());
        assert_eq!(all[WIN], own, "{time}, once more");
        assert!(to_send_again(&all, &mut slots, 1).is_empty(), "{time}");
    }
}

/// The part of `src` from `from` up to `to`.
fn part<'a>(src: &'a str, from: &str, to: &str) -> &'a str {
    let start = src.find(from).unwrap_or_else(|| panic!("{from} is there"));
    let len = src[start..].find(to).unwrap_or_else(|| panic!("{to}"));
    &src[start..start + len]
}

/// A draft goes again only from a drafts list just taken in, and one is read
/// for it when the push channel connects.
#[test]
fn a_draft_goes_again_only_after_a_drafts_list() {
    let src = include_str!("backend_chat.rs");
    assert_eq!(src.matches("roam_left_drafts();").count(), 1);
    let taken = part(src, "fn apply_roamed(", "fn roam_left_drafts(");
    let steps = [
        "take_in(drafts, slot, ",
        "save_drafts(",
        "self.roam_left_drafts();",
    ];
    for pair in steps.windows(2) {
        let at = |s: &str| taken.find(s).unwrap_or_else(|| panic!("{s}"));
        assert!(at(pair[0]) < at(pair[1]), "{pair:?}");
    }
    let goes = part(src, "fn roam_left_drafts(", "fn push_connected(");
    assert!(goes.find("if drafts_sealed()") < goes.find("to_send_again("));
    let connect = part(src, "fn push_connected(", "fn sync_roamed_drafts(");
    for s in ["roam_again::connected();", "self.sync_roamed_drafts();"] {
        assert!(connect.contains(s), "{s}");
    }
    let pushes = include_str!("backend_qobject.rs");
    let connected = part(pushes, "EventKind::Connected {", "continue;");
    assert!(connected.contains("this.push_connected()"));
}
