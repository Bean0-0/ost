// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

pragma Singleton
import QtQuick
import "presence.mjs" as P

// Presence as every view shows it: the one place QML turns a presence
// value (availability or activity, any case) into a badge kind or a label
// (presence.mjs holds the tables). Rust's twin is
// teams_cli::api::presence::Kind (the tray's menu, the TUI).
QtObject {
    /// Badge kinds by the value in lower case (a lookup, for delegates):
    /// `Presence.kinds[p.toLowerCase()] || "unknown"`.
    readonly property var kinds: P.KINDS
    /// available, away, busy, dnd, oof, offline, blocked or unknown.
    function kind(p) { return P.kind(p) }

    /// Your settable statuses, as Teams' status menu lists and names them
    /// (the account flyout; the tray's is desktop/src/tray.rs).
    readonly property var statuses: [
        { key: "Available", label: qsTr("Available") },
        { key: "Busy", label: qsTr("Busy") },
        { key: "DoNotDisturb", label: qsTr("Do not disturb") },
        { key: "BeRightBack", label: qsTr("Be right back") },
        { key: "Away", label: qsTr("Appear away") },
        { key: "Offline", label: qsTr("Appear offline") },
    ]

    /// The status as Teams names it on cards, lists and the tray
    /// ("Available", "Be right back", "Offline"…), or "" for a value with
    /// no status of its own (Presenting, OutOfOffice: the caller decides).
    function label(p) {
        switch (P.status(p)) {
        case "Available": return qsTr("Available")
        case "Away": return qsTr("Away")
        case "BeRightBack": return qsTr("Be right back")
        case "Busy": return qsTr("Busy")
        case "DoNotDisturb": return qsTr("Do not disturb")
        case "Offline": return qsTr("Offline")
        }
        return ""
    }

    // Teams' "Last seen" time (its LPC host, `Me`): under an hour "{n} m
    // ago" / "{n} minutes ago" (the compact card's short units, the full
    // card's long ones; "minute" for 1), under a day "{n} h ago" / "{n}
    // hours ago", "Yesterday" from 24 to 48 hours, then the date; whole
    // units, rounded down; "Just now" under a minute.
    function lastSeenAgo(t, longForm, dateText) {
        const s = Math.floor((Date.now() - t) / 1000)
        const h = Math.floor(s / 3600), m = Math.floor((s - h * 3600) / 60)
        const ago = (n, u) => qsTr("%d %u ago", "livePersonaCard:k36g9nwlf").replace(/%d %u/i, n + " " + u)
        if (h > 48) return dateText(t)
        if (h >= 24) return qsTr("Yesterday", "livePersonaCard:kax87tkxj")
        if (h > 0) return ago(h, longForm ? (h === 1 ? qsTr("hour", "livePersonaCard:k2blo0vph") : qsTr("hours", "livePersonaCard:k9kk9oeiq")) : qsTr("h", "livePersonaCard:k8ch74srv"))
        if (m > 0) return ago(m, longForm ? (m === 1 ? qsTr("minute", "livePersonaCard:k7ivqbc85") : qsTr("minutes", "livePersonaCard:k3juwu86a")) : qsTr("m", "livePersonaCard:k5r9cziff"))
        return qsTr("Just now", "livePersonaCard:k5ly2dogc")
    }
    /// "Last seen {ago}" for someone Away, Be right back or Offline who was
    /// active within a year (`iso`), else "". `dateText(ms)` words a date.
    function lastSeen(availability, iso, longForm, dateText) {
        const s = P.status(availability), t = Date.parse(iso || "")
        if (availability && s !== "Away" && s !== "BeRightBack" && s !== "Offline") return ""
        if (!t || Date.now() - t > 365 * 24 * 3600 * 1000) return ""
        return qsTr("Last seen %1").arg(lastSeenAgo(t, longForm, dateText))
    }

    /// Your status line, as Teams' profile flyout and title bar word it
    /// (nova:me_control_presence_activity_*: "In a call", "Focusing",
    /// "Busy, Out of office", "Out of office"…). `p`: {availability,
    /// activity, outOfOffice, focus}.
    function selfLabel(p) {
        const s = P.selfStatus(p)
        const w = selfWord(s.word)
        return s.outOfOffice ? qsTr("%1, Out of office").arg(w) : w
    }
    function selfWord(w) {
        switch (w) {
        case "Available": return qsTr("Available")
        case "Away": return qsTr("Away")
        case "BeRightBack": return qsTr("Be right back")
        case "Busy": return qsTr("Busy")
        case "DoNotDisturb": return qsTr("Do not disturb")
        case "Focusing": return qsTr("Focusing")
        case "InACall": return qsTr("In a call")
        case "InAMeeting": return qsTr("In a meeting")
        case "Offline": return qsTr("Offline")
        case "Presenting": return qsTr("Presenting")
        case "OutOfOffice": return qsTr("Out of office")
        }
        return qsTr("Unknown")
    }
    /// Teams' availability order (Available 0 … Offline 7, -1 unknown).
    function rank(p) { return P.rank(p) }

    /// A call activity as Teams names it ("In a call", "In a conference
    /// call", "In a meeting", "Presenting"), or "".
    function activityLabel(a) {
        switch (P.activity(a)) {
        case "InACall": return qsTr("In a call")
        case "InAConferenceCall": return qsTr("In a conference call")
        case "InAMeeting": return qsTr("In a meeting")
        case "Presenting": return qsTr("Presenting")
        }
        return ""
    }
}
