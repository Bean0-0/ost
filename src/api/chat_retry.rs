// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! When a chat-service request that failed goes again, as Teams' chat
//! transport has it (26334's ChatService retry policy, read in its code):
//! up to four more tries, 1 s apart, then 2, 4 and 8, or as long as the
//! answer asks for (`Retry-After`; over five minutes: no more tries).
//! Offline it is two more, after a 502 or 503 three, after a 401 one; a 429
//! and any other 5xx take all four, a 403 and any other refusal none. The
//! outbox's sends have the same table but for offline
//! ([`super::outbox::transport_retry`]).

use super::client::{HttpError, is_unauthorized};
use super::outbox::{Counts, transport_retry};
use std::time::Duration;

/// Teams' tries after one that reached nobody (ChatService
/// maxRetryCountForOfflineResponse).
const OFFLINE_RETRIES: u32 = 2;

/// The tries of one request so far.
#[derive(Debug, Default)]
pub struct Tries {
    made: u32,
    offline: u32,
    counts: Counts,
}

impl Tries {
    /// How long to wait before the next try, now that one ended with `e`;
    /// None: there is none. What isn't the network's or the service's
    /// answer (a sign-in that isn't to be used, say) isn't tried again.
    pub fn next(&mut self, e: &anyhow::Error) -> Option<Duration> {
        let answer = e.chain().find_map(|c| c.downcast_ref::<HttpError>());
        let status = match answer {
            Some(h) => Some(h.status),
            None if is_unauthorized(e) => Some(401),
            None if e.chain().any(|c| c.is::<reqwest::Error>()) => None,
            None => return None,
        };
        if status.is_none() {
            self.offline += 1;
            if self.offline > OFFLINE_RETRIES {
                return None;
            }
        }
        let asked = answer
            .and_then(|h| h.retry_after)
            .map(|w| w.as_millis() as u64);
        let wait = transport_retry(self.made, status, &mut self.counts, asked)?;
        self.made += 1;
        Some(wait)
    }
}

/// Whether the request that ended with `e` may have done its work all the
/// same: no answer came to it, or a server error did. One that reached
/// nobody, or was refused, did nothing.
pub fn may_have_gone(e: &anyhow::Error) -> bool {
    if let Some(h) = e.chain().find_map(|c| c.downcast_ref::<HttpError>()) {
        return h.status >= 500;
    }
    if is_unauthorized(e) {
        return false;
    }
    e.chain()
        .find_map(|c| c.downcast_ref::<reqwest::Error>())
        .is_none_or(|r| !r.is_connect() && !r.is_builder())
}

#[cfg(test)]
#[path = "chat_retry_tests.rs"]
mod tests;
