// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! A draft that didn't get to Teams goes again (TASK-1208). One save of a
//! draft there is [`send`]: tried again as Teams tries it, each time with a
//! look at whose sign-in it has, and never made twice. One that never went
//! is known by its times, over a restart too ([`left_here`]), and goes with
//! the next drafts list once that is taken in ([`to_send_again`]): at a
//! start, when the push channel connects again, and when a chat opens. Teams
//! leaves such a draft until its next edit; this is one step more.

use super::{
    AtomicU64, Draft, HashMap, Ordering, RoamSlot, TeamsClient, api,
    chat::{DRAFTS_LEFT_ALONE, post_fields_only},
    draft_boxes::{draft_chat, roams_key},
    short_error,
};
use api::chat_retry::{Tries, may_have_gone};
use api::client::{HttpError, is_unauthorized};
use std::time::Duration;
use teams_cli::identity::AccountIdentity;

/// Whether `d` isn't at Teams as it is here: it was to roam, and was changed
/// here since it last went (or never did). Its times, which are kept with
/// it, say so. One that never was to roam (Teams' switch off) isn't left.
pub(super) fn left_here(d: &Draft) -> bool {
    !post_fields_only(d) && d.roam.as_ref().is_some_and(|r| r.synced < d.time)
}

/// `d`'s text of `edited_ms` is there as `id`, answered at `now_ms`. Changed
/// here since, it isn't in step: its own save is still to go.
pub(super) fn is_there(d: &mut Draft, id: String, edited_ms: i64, now_ms: i64) {
    let in_step = d.time as i64 <= edited_ms;
    let r = d.roam.get_or_insert_with(Default::default);
    r.id = id;
    r.synced = if in_step { now_ms } else { edited_ms } as u64;
}

/// Which connection of the push channel this is, the start's being the first.
static CONNECTION: AtomicU64 = AtomicU64::new(1);

/// The push channel is connected (again).
pub(super) fn connected() {
    CONNECTION.fetch_add(1, Ordering::SeqCst);
}

pub(super) fn connection() -> u64 {
    CONNECTION.load(Ordering::SeqCst)
}

/// The drafts left here that go again now, by their keys, the oldest edit
/// first: after a drafts list was taken in, so none goes over a newer one of
/// another device's. Each once in a `connection`. Not one whose save is on
/// its way, nor one with another device's beside it that waits for its
/// answer ("There's a draft saved from another platform").
pub(super) fn to_send_again(
    all: &HashMap<String, Draft>,
    slots: &mut HashMap<String, RoamSlot>,
    connection: u64,
) -> Vec<String> {
    let mut left: Vec<(u64, &String)> = all
        .iter()
        .filter(|(key, d)| left_here(d) && d.conflict.is_none() && roams_key(all, key) == **key)
        .map(|(key, d)| (d.time, key))
        .collect();
    left.sort();
    left.retain(|(_, key)| {
        let slot = slots.entry(draft_chat(key).to_string()).or_default();
        let goes = !slot.pending && slot.again < connection;
        if goes {
            slot.again = connection;
        }
        goes
    });
    left.into_iter().map(|(_, key)| key.clone()).collect()
}

/// One save of a chat's draft at Teams.
pub(super) struct Save {
    /// The chat, or a channel post's reply key.
    pub(super) chat: String,
    pub(super) client_message_id: String,
    /// Its HTML and mentions; None once it is sent or cleared: its delete.
    pub(super) form: Option<(String, String)>,
    pub(super) display_name: String,
    /// When it was last changed here (epoch ms).
    pub(super) edited_ms: i64,
}

/// `save` at Teams, where the chat's draft is `id` (None: it has none), tried
/// again as Teams does while `pause` (the wait before each further try) says
/// to go on. Its id there then, None after a delete. `may` says whether it
/// goes with a sign-in: only its own account's.
///
/// `unsure` is the client message id of a draft of this chat whose first
/// save had no answer, so it may be there with an id not known here: it is
/// looked for before anything is made there. It is set and cleared here.
pub(super) async fn send<P, F>(
    save: &Save,
    id: Option<&str>,
    unsure: &mut Option<String>,
    may: impl Fn(Option<&AccountIdentity>) -> bool,
    mut pause: P,
) -> anyhow::Result<Option<String>>
where
    P: FnMut(Duration) -> F,
    F: Future<Output = bool>,
{
    let mut tries = Tries::default();
    loop {
        let e = match once(save, id, unsure, &may).await {
            Ok(there) => {
                *unsure = None;
                return Ok(there);
            }
            Err(e) => e,
        };
        let Some(wait) = tries.next(&e) else {
            return Err(e);
        };
        if !pause(wait).await {
            return Err(e);
        }
        // (The one try a refused token gets goes with a renewed one, as a
        // message's: TeamsClient::new alone renews one near its end.)
        if is_unauthorized(&e)
            && let Err(e) = teams_cli::auth::oauth::refresh().await
        {
            tracing::warn!("sign-in not renewed for a draft: {}", short_error(&e));
        }
    }
}

/// One try of [`send`].
async fn once(
    save: &Save,
    id: Option<&str>,
    unsure: &mut Option<String>,
    may: &impl Fn(Option<&AccountIdentity>) -> bool,
) -> anyhow::Result<Option<String>> {
    let client = TeamsClient::new().await?;
    // Asked after every wait, last before each request, a delete's too:
    // another account may have signed in meanwhile (TASK-1153).
    let asks = || -> anyhow::Result<()> {
        anyhow::ensure!(may(client.identity()), DRAFTS_LEFT_ALONE);
        Ok(())
    };
    let mut id = id.map(str::to_string);
    if let Some(cmid) = unsure.as_deref() {
        asks()?;
        id = api::drafts::saved_as(&client, &save.chat, cmid)
            .await?
            .or(id);
    }
    let chat = save.chat.as_str();
    asks()?;
    let Some((content, mentions)) = &save.form else {
        if let Some(id) = &id {
            api::drafts::delete(&client, id).await?;
            tracing::info!("DRAFT roam deleted {id} for {chat}");
        }
        return Ok(None);
    };
    // A thread view's draft: the channel and its post.
    let (conv, reply_to) = chat.split_once(";messageid=").unwrap_or((chat, ""));
    let mut o = api::drafts::Outgoing {
        chat: conv,
        reply_to,
        client_message_id: &save.client_message_id,
        content,
        mentions,
        display_name: &save.display_name,
        now_ms: teams_cli::clock::now_ms(),
        edited_ms: save.edited_ms,
        id: id.as_deref(),
    };
    if let Some(id) = &id {
        match api::drafts::update(&client, &o).await {
            Ok(()) => {
                tracing::info!("DRAFT roam saved {id} for {chat}");
                return Ok(Some(id.clone()));
            }
            // (Not there any more: a new one, as this text is.)
            Err(e) if not_there(&e) => o.id = None,
            Err(e) => return Err(e),
        }
    }
    let made = api::drafts::create(&client, &o).await;
    if made.as_ref().is_err_and(may_have_gone) {
        *unsure = Some(save.client_message_id.clone());
    }
    let id = made?;
    tracing::info!("DRAFT roam saved {id} for {chat}");
    Ok(Some(id))
}

/// Whether the service has no draft under the id asked for.
fn not_there(e: &anyhow::Error) -> bool {
    e.chain()
        .find_map(|c| c.downcast_ref::<HttpError>())
        .is_some_and(|h| matches!(h.status, 404 | 410))
}

#[cfg(test)]
#[path = "backend_roam_again_tests.rs"]
mod tests;
