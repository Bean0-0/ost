# drills.py: puts every drill into the source at once, each behind DRILL=<id>, so one build serves all of them.
# "drills.py back" puts the source back. Each text replaced must occur exactly once in its file.
import sys, pathlib
OPT, CALL, CAL = 'src/api/meeting_options.rs', 'desktop/src/backend_calling_logic.rs', 'desktop/src/backend_calendar_logic.rs'
ON = 'teams_cli::api::meeting_options::drill_on'
E = [
  (OPT, 'if status == reqwest::StatusCode::EXPECTATION_FAILED', 'if !drill_on("r1") && status == reqwest::StatusCode::EXPECTATION_FAILED'),
  (OPT, 'Some("PeopleSelection" | "PresenterSelection") => {', 'Some("PeopleSelection" | "PresenterSelection") if !drill_on("r2") => {'),
  (CALL, 'let mut v = next.unwrap_or(before);', 'let mut v = if ' + ON + '("r3") { next.unwrap_or_default() } else { next.unwrap_or(before) };'),
  (CAL, 'if op == "setEventOptions" || op == "setPersonalMeetingOptions" {', 'if !' + ON + '("r4") && (op == "setEventOptions" || op == "setPersonalMeetingOptions") {'),
]
TAIL = '\n/// DRILL=<id> switches one drill on (never committed).\npub fn drill_on(id: &str) -> bool {\n    std::env::var("DRILL").is_ok_and(|d| d == id)\n}\n'
FILES = (OPT, CALL, CAL)
if sys.argv[1:] == ['back']:
    for f in FILES:
        k = pathlib.Path(f + '.kept'); pathlib.Path(f).write_text(k.read_text()); k.unlink()
    sys.exit(0)
for f in FILES:
    p = pathlib.Path(f); t = p.read_text(); pathlib.Path(f + '.kept').write_text(t)
    for g, a, b in E:
        if g != f: continue
        assert t.count(a) == 1, (a, t.count(a))
        t = t.replace(a, b)
    p.write_text(t + (TAIL if f == OPT else ''))
