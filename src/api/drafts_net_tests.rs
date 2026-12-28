// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! Roamed drafts against the local test server: the drafts list, and a
//! draft's create, update and delete requests.

use super::*;
use crate::test_support::{MockServer, Reply};
use serde_json::json;

const DRAFTS: &str = "https://amer.ng.msg.teams.microsoft.com/v1/users/ME/drafts";

fn outgoing(id: Option<&'static str>) -> Outgoing<'static> {
    Outgoing {
        chat: "19:chat@thread.v2",
        reply_to: "",
        client_message_id: "123",
        content: "<p>hi</p>",
        mentions: "",
        display_name: "Test User",
        now_ms: 1_794_831_861_119,
        edited_ms: 1_794_831_860_700,
        id,
    }
}

#[tokio::test]
async fn the_drafts_list_is_read_and_a_missing_one_is_empty() {
    let server = MockServer::start();
    let client = server.sign_in();
    server.json(
        "GET",
        DRAFTS,
        200,
        json!({"drafts": [{"id": "1", "draftType": "RegularDraft",
                           "innerThreadId": "19:chat@thread.v2", "content": "<p>x</p>"}]}),
    );
    let page_v = page(&client).await.unwrap();
    assert_eq!(roamed_from(&page_v).len(), 1);
    let sent = server.requests_to(DRAFTS);
    assert_eq!(sent[0].query("pageSize").as_deref(), Some("200"));
    assert_eq!(
        sent[0].header("authentication"),
        Some("skypetoken=test-skype")
    );

    server.json("GET", DRAFTS, 404, json!({}));
    // (None, and said to be no list: TASK-1001.)
    assert_eq!(
        page(&client).await.unwrap(),
        json!({"drafts": [], "missing": true})
    );
    // (A missing list is kept, TASK-0916, until a push or a write says it
    // may exist: the open's request count test holds that.)
    crate::api::missing::changed(crate::api::missing::What::Drafts);
    server.json("GET", DRAFTS, 500, json!({}));
    assert!(page(&client).await.is_err());

    server.on("GET", DRAFTS, |_| Reply::text(200, "nope"));
    let e = page(&client).await.unwrap_err();
    assert!(format!("{e:#}").contains("Drafts reply"), "{e:#}");
}

#[tokio::test]
async fn a_new_draft_takes_its_id_from_the_location() {
    let server = MockServer::start();
    let client = server.sign_in();
    server.on("POST", DRAFTS, |req| {
        assert_eq!(req.json(), roam_body(&outgoing(None)));
        Reply::status(201).header("location", &format!("{DRAFTS}/1794831861119/"))
    });
    assert_eq!(
        create(&client, &outgoing(None)).await.unwrap(),
        "1794831861119"
    );
    assert_eq!(server.requests_to(DRAFTS)[0].method, "POST");

    // No usable id in the answer is an error.
    for location in [None, Some("https://x/drafts/abc"), Some("")] {
        server.on("POST", DRAFTS, move |_| match location {
            Some(l) => Reply::status(201).header("location", l),
            None => Reply::status(201),
        });
        let e = create(&client, &outgoing(None)).await.unwrap_err();
        assert!(e.to_string().contains("gave no id"), "{e}");
    }

    server.on("POST", DRAFTS, |_| Reply::status(403));
    assert!(create(&client, &outgoing(None)).await.is_err());
}

/// A draft whose save had no answer is told by its client message id and
/// its thread: the newest there, and not one that is deleted.
#[tokio::test]
async fn a_draft_is_found_by_its_client_message_id() {
    let server = MockServer::start();
    let client = server.sign_in();
    let one = |id: &str, thread: &str, content: &str| {
        json!({"id": id, "version": id, "clientmessageid": "123", "content": content,
               "draftType": "RegularDraft", "innerThreadId": thread})
    };
    let mut other = one("9", "19:chat@thread.v2", "<p>x</p>");
    other["clientmessageid"] = json!("124");
    let list = json!({"drafts": [
        one("5", "19:chat@thread.v2", "<p>x</p>"),
        one("6", "19:chat@thread.v2", "<p>x</p>"),
        one("7", "19:chat@thread.v2", ""),
        one("8", "19:chat@thread.v2;messageid=99", "<p>x</p>"),
        other,
    ]});
    server.json("GET", DRAFTS, 200, list);
    for (thread, cmid, id) in [
        ("19:chat@thread.v2", "123", Some("6")),
        ("19:chat@thread.v2;messageid=99", "123", Some("8")),
        ("19:chat@thread.v2", "125", None),
        ("19:other@thread.v2", "123", None),
    ] {
        let found = saved_as(&client, thread, cmid).await.unwrap();
        assert_eq!(found.as_deref(), id, "{thread} {cmid}");
    }
    server.json("GET", DRAFTS, 500, json!({}));
    let unknown = saved_as(&client, "19:chat@thread.v2", "123").await;
    assert!(unknown.is_err(), "no list says nothing");
}

#[tokio::test]
async fn a_changed_draft_is_put_under_its_id() {
    let server = MockServer::start();
    let client = server.sign_in();
    // Without a numeric id nothing is sent.
    for id in [None, Some(""), Some("12a")] {
        assert!(update(&client, &outgoing(id)).await.is_err());
    }
    assert!(server.requests().is_empty());

    server.on("PUT", DRAFTS, |_| Reply::status(200));
    update(&client, &outgoing(Some("42"))).await.unwrap();
    let sent = server.requests_to(DRAFTS);
    assert_eq!(sent.len(), 1);
    assert_eq!(sent[0].method, "PUT");
    assert_eq!(sent[0].path(), "/v1/users/ME/drafts/42");
    assert_eq!(sent[0].json()["message"]["id"], "42");

    server.on("PUT", DRAFTS, |_| Reply::status(500));
    assert!(update(&client, &outgoing(Some("42"))).await.is_err());
}

#[tokio::test]
async fn deleting_a_draft_that_is_already_gone_is_fine() {
    let server = MockServer::start();
    let client = server.sign_in();
    assert!(delete(&client, "").await.is_err());
    assert!(delete(&client, "x1").await.is_err());
    assert!(server.requests().is_empty());

    server.on("DELETE", DRAFTS, |_| Reply::status(200));
    delete(&client, "7").await.unwrap();
    let sent = server.requests_to(DRAFTS);
    assert_eq!(
        (sent[0].method.as_str(), sent[0].path().as_str()),
        ("DELETE", "/v1/users/ME/drafts/7")
    );

    server.on("DELETE", DRAFTS, |_| Reply::status(404));
    delete(&client, "7").await.unwrap();

    server.on("DELETE", DRAFTS, |_| Reply::status(500));
    assert!(delete(&client, "7").await.is_err());
}

#[test]
fn deleted_and_odd_drafts_in_the_list() {
    let r = roamed_from(&json!({"drafts": [
        // Deleted: no content, or a delete time.
        {"id": 5, "draftType": "RegularDraft", "innerThreadId": "19:a@thread.v2;messageid=99",
         "content": "", "properties": {"edittime": "17"}},
        {"id": "6", "properties": {"draftType": "RegularDraft", "deletetime": 1, "mentions": "[{}]"},
         "innerThreadId": "19:b@thread.v2", "content": "<p>x</p>", "version": 18},
        // No chat, or not a regular draft: left out.
        {"id": "7", "draftType": "RegularDraft", "innerThreadId": "", "content": "x"},
        {"id": "8", "draftType": "Other", "innerThreadId": "19:c@thread.v2", "content": "x"}
    ]}));
    assert_eq!(r.len(), 2);
    assert_eq!(r[0].id, "5");
    assert_eq!(
        (r[0].chat.as_str(), r[0].reply_to.as_str()),
        ("19:a@thread.v2", "99")
    );
    assert!(r[0].deleted);
    assert_eq!(r[0].time_ms, 17);
    assert_eq!(r[0].mentions, "[]");
    assert!(r[1].deleted);
    assert_eq!(r[1].time_ms, 18);
    assert_eq!((r[0].edited_ms, r[1].edited_ms), (17, 18));
    assert_eq!(r[1].mentions, "[{}]");
    assert!(roamed_from(&json!({})).is_empty());
}
