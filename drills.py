# drills.py in|back: the drills behind DRILL=D1..D3 (one build; DRILL unset is the control), and the source back.
import sys, pathlib
T = 'src/calling/apm.rs'
ON = 'std::env::var("DRILL").as_deref() == Ok("%s")'
EDITS = [
 # D1: every session that ends stops the processing, as before the fix. D2: none does.
 ('        if self.sessions == 0 {\n', '        if (self.sessions == 0 || %s) && !(%s) {\n' % (ON % 'D1', ON % 'D2')),
 # D3: a session that starts isn't counted.
 ('        running().sessions += 1;\n', '        if !(%s) {\n            running().sessions += 1;\n        }\n' % (ON % 'D3')),
]
p, k = pathlib.Path(T), pathlib.Path(T + '.kept')
if sys.argv[1] == 'back':
    if k.exists(): p.write_text(k.read_text()); k.unlink()
    sys.exit(0)
t = p.read_text(); k.write_text(t)
for n, (a, b) in enumerate(EDITS):
    assert t.count(a) == 1, (n, t.count(a))
    t = t.replace(a, b)
p.write_text(t); print('drills in')
