// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

use super::*;
use crate::test_support::{MockServer, Reply};

const DRAFTS: &str = "https://amer.ng.msg.teams.microsoft.com/v1/users/ME/drafts";

fn answered(status: u16, retry_after: Option<u64>) -> anyhow::Error {
    let e = HttpError {
        status,
        url: DRAFTS.into(),
        body: String::new(),
        retry_after: retry_after.map(Duration::from_secs),
    };
    anyhow::Error::from(e).context("a draft's save")
}

/// The seconds waited before each further try, `e` ending every one.
fn waits(e: &anyhow::Error) -> Vec<u64> {
    let mut tries = Tries::default();
    std::iter::from_fn(|| tries.next(e).map(|w| w.as_secs()))
        .take(20)
        .collect()
}

/// A request over the test server: what a refused token, a dropped
/// connection and a network that's gone look like.
async fn failed(server: &MockServer) -> anyhow::Error {
    let client = server.sign_in();
    client.chat_get(DRAFTS).await.expect_err("it failed")
}

#[tokio::test]
async fn each_failure_is_tried_again_as_often_as_teams_does() {
    for (status, expected) in [
        (429, vec![1, 2, 4, 8]),
        (500, vec![1, 2, 4, 8]),
        (504, vec![1, 2, 4, 8]),
        (502, vec![1, 2, 4]),
        (503, vec![1, 2, 4]),
        (401, vec![1]),
        (400, vec![]),
        (403, vec![]),
        (404, vec![]),
    ] {
        assert_eq!(waits(&answered(status, None)), expected, "{status}");
    }
    let server = MockServer::start();
    server.on("GET", DRAFTS, |_| Reply::status(401));
    assert_eq!(waits(&failed(&server).await), [1], "a refused token");
    server.on("GET", DRAFTS, |_| Reply::hang_up());
    assert_eq!(waits(&failed(&server).await), [1, 2], "no answer");
    server.go_offline();
    assert_eq!(waits(&failed(&server).await), [1, 2], "no network");
    // Nothing the network or the service said.
    assert!(waits(&anyhow::anyhow!("another account's sign-in")).is_empty());
}

/// The counts are each failure's own, within the four tries of them all.
#[test]
fn mixed_failures_share_the_four_tries() {
    let mut tries = Tries::default();
    let mut next = |status| tries.next(&answered(status, None)).map(|w| w.as_secs());
    assert_eq!(next(503), Some(1));
    assert_eq!(next(401), Some(2));
    assert_eq!(next(502), Some(4));
    assert_eq!(next(503), Some(8));
    assert_eq!(next(500), None, "the fifth");
}

#[test]
fn a_wait_the_service_asks_for_is_kept() {
    assert_eq!(waits(&answered(429, Some(3))), [3, 3, 4, 8]);
    assert_eq!(waits(&answered(503, Some(300))), [300, 300, 300]);
    assert!(
        waits(&answered(429, Some(301))).is_empty(),
        "over 5 minutes"
    );
}

/// What a request that failed may have done all the same.
#[tokio::test]
async fn only_an_unanswered_request_may_have_gone() {
    for (status, gone) in [(500, true), (503, true), (429, false), (403, false)] {
        assert_eq!(may_have_gone(&answered(status, None)), gone, "{status}");
    }
    let server = MockServer::start();
    server.on("GET", DRAFTS, |_| Reply::hang_up());
    assert!(may_have_gone(&failed(&server).await), "no answer");
    server.on("GET", DRAFTS, |_| Reply::status(401));
    assert!(!may_have_gone(&failed(&server).await), "a refused token");
    server.go_offline();
    assert!(!may_have_gone(&failed(&server).await), "no network");
    // (An answer without the new draft's id.)
    assert!(may_have_gone(&anyhow::anyhow!("no id")));
}
