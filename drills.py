# drills.py in|back
#   in: the drills behind DRILL=<id> (one build; DRILL unset is the control)
#   back: the source back. Each text must occur exactly once.
import sys, pathlib
C, D = 'src/api/chat_retry.rs', 'src/api/drafts.rs'
A, S = ('desktop/src/' + f for f in ('backend_roam_again.rs', 'backend_roam_step.rs'))
on = lambda d: '(std::env::var("DRILL").as_deref() == Ok("%s"))' % d
P = [
  # offline: a draft goes on being tried offline as after any other failure.
  (C, 'if self.offline > OFFLINE_RETRIES {', 'if !%s && self.offline > OFFLINE_RETRIES {' % on('offline')),
  # refused: a 403 is tried again.
  (C, '            Some(h) => Some(h.status),\n', '            Some(h) => Some(if %s && h.status == 403 { 500 } else { h.status }),\n' % on('refused')),
  # blind: a save with no answer counts as one that did nothing.
  (C, 'pub fn may_have_gone(e: &anyhow::Error) -> bool {\n', 'pub fn may_have_gone(e: &anyhow::Error) -> bool {\n    if %s {\n        return false;\n    }\n' % on('blind')),
  # sendtime: what goes says the request's time, not the edit's.
  (D, '"timestamp": o.edited_ms.to_string(),\n        },', '"timestamp": (if %s { o.now_ms } else { o.edited_ms }).to_string(),\n        },' % on('sendtime')),
  # readtime: another device's draft is as new as its save there.
  (D, '            edited_ms: epoch_ms(props.get("timestamp"))\n', '            edited_ms: epoch_ms(props.get("timestamp").filter(|_| !%s))\n' % on('readtime')),
  # asks: a try goes with any sign-in.
  (A, 'anyhow::ensure!(may(client.identity()), DRAFTS_LEFT_ALONE);', 'anyhow::ensure!(%s || may(client.identity()), DRAFTS_LEFT_ALONE);' % on('asks')),
  # again: a draft goes again with every list.
  (A, '            slot.again = connection;\n', '            slot.again = if %s { 0 } else { connection };\n' % on('again')),
  # unasked: one with another device's beside it goes all the same.
  (A, 'd.conflict.is_none()', '(%s || d.conflict.is_none())' % on('unasked')),
  # placed: only a draft that never was there counts as left.
  (A, 'r.synced < d.time)', 'if %s { r.id.is_empty() } else { r.synced < d.time })' % on('placed')),
  # during: an edit made during a save counts as there with it.
  (A, 'let in_step = d.time as i64 <= edited_ms;', 'let in_step = %s || d.time as i64 <= edited_ms;' % on('during')),
  # look: a draft whose first save had no answer isn't looked for.
  (A, 'if let Some(cmid) = unsure.as_deref() {', 'if let Some(cmid) = unsure.as_deref().filter(|_| !%s) {' % on('look')),
  # anew: one gone there under its id is left.
  (A, 'Err(e) if not_there(&e) => o.id = None,', 'Err(e) if !%s && not_there(&e) => o.id = None,' % on('anew')),
  # cleared: a text kept after a delete there keeps its place there.
  (S, 'Some(d) => d.roam = None,', 'Some(d) => { if !%s { d.roam = None } }' % on('cleared')),
  # over: this device's edit goes over a newer one there.
  (S, 'if r.edited_ms.max(0) as u64 <= d.time {', 'if %s || r.edited_ms.max(0) as u64 <= d.time {' % on('over')),
  # cmid: a draft there isn't known by its client message id.
  (S, '.filter(|c| known.is_none() && !c.is_empty());', '.filter(|c| !%s && known.is_none() && !c.is_empty());' % on('cmid')),
  # box: a list is taken in for the main window's box, whichever draft is there.
  (S, '    let at = roams_key(all, chat);\n', '    let at = if %s { chat.to_string() } else { roams_key(all, chat) };\n' % on('box')),
]
if sys.argv[1] == 'ids':
    import re
    print(' '.join(re.search(r'Ok\("(\w+)"\)', b).group(1) for _, _, b in P)); sys.exit(0)
if sys.argv[1] == 'back':
    for f in (C, D, A, S):
        k = pathlib.Path(f + '.kept')
        if k.exists(): pathlib.Path(f).write_text(k.read_text()); k.unlink()
    sys.exit(0)
new = {}
for f, a, b in P:
    t = new.get(f) or pathlib.Path(f).read_text()
    if t.count(a) != 1: print('drill text', t.count(a), 'times in', f, ':', a[:70]); sys.exit(1)
    new[f] = t.replace(a, b)
for f, t in new.items():
    pathlib.Path(f + '.kept').write_text(pathlib.Path(f).read_text()); pathlib.Path(f).write_text(t)
print('drills in', len(P))
