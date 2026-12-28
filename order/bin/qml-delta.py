#!/usr/bin/env python3
import base64
import fcntl
import hashlib
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time


def git(*a, cwd):
    return subprocess.run(["git", *a], cwd=cwd, capture_output=True, text=True, check=True).stdout


class LintFailed(Exception):
    """qmllint gave no report for a file."""


class NotJudged(Exception):
    """qmllint couldn't be judged here: the memory cap, the lock, or no memory to start."""


PREFIX = [os.path.join(os.path.dirname(os.path.realpath(__file__)), "qmllint-local"), "--bin"]
NOT_JUDGED = (74, 75, 137)


WRAP = (
        "import json,os,subprocess,sys,tempfile\n"
        "sys.path.insert(0, os.path.join(sys.argv[1], 'tools', 'lint'))\n"
        "import qmllint\n"
        "s = tempfile.mkdtemp(dir=sys.argv[3])\n"
        "t = qmllint.types_dir(s)\n"
        "src = os.path.join(sys.argv[1], sys.argv[2])\n"
        "m = qmllint.mirror_of(os.path.dirname(src), s)\n"
        "copy = os.path.join(m, os.path.basename(src))\n"
        "line = None\n"
        "if hasattr(qmllint, 'with_canary'):\n"
        "    text, line = qmllint.with_canary(open(src, encoding='utf-8').read())\n"
        "    if text is None: line = None\n"
        "    else:\n"
        "        os.unlink(copy)\n"
        "        open(copy, 'w', encoding='utf-8').write(text)\n"
        "o = os.path.join(s, 'out.json')\n"
        "q = subprocess.run(json.loads(sys.argv[4]) + [qmllint.QMLLINT, '-I', t, '--json', o, copy], capture_output=True, text=True)\n"
        "if not os.path.exists(o):\n"
        "    print(json.dumps({'error': {'exit': q.returncode, 'stderr': (q.stderr or q.stdout or '').strip()[-600:]}}))\n"
        "    sys.exit(0)\n"
        "print(json.dumps({'report': json.load(open(o)), 'canary_line': line}))\n"
)


def findings(tree, rel, scratch_root, qmllint):
    """([[category, line, message]], cut short: True, False or None for no canary in this tree) for tree/rel
    from the qmllint at this path, with the tree's own tools/lint/qmllint.py."""
    r = subprocess.run([sys.executable, "-I", "-c", WRAP, tree, rel, scratch_root, json.dumps(PREFIX)],
                       capture_output=True, text=True, env=dict(os.environ, QMLLINT=qmllint))
    if r.returncode != 0:
        raise LintFailed(r.stderr.strip().splitlines()[-1] if r.stderr.strip() else f"the qmllint wrapper ended with {r.returncode}")
    return judge_out(json.loads(r.stdout))


def judge_out(out):
    """findings()'s answer from the wrapper's JSON (here or from a box)."""
    if "error" in out:
        e = out["error"]
        if e["exit"] in NOT_JUDGED and "NOT JUDGED here: needs a box/CI (" in e["stderr"]:
            raise NotJudged(e["stderr"].rsplit("needs a box/CI (", 1)[1].rstrip().removesuffix(")"))
        how = f"killed by signal {-e['exit']}" if e["exit"] < 0 else f"exit {e['exit']}"
        raise LintFailed(f"qmllint wrote no report ({how}): {e['stderr'] or 'it printed nothing'}")
    line = out["canary_line"]
    found, canary = [], 0
    for entry in out["report"].get("files", []):
        for w in entry.get("warnings", []):
            if line is not None and w.get("line") == line:
                canary += 1
            else:
                found.append([w.get("id") or w.get("type") or "unknown", w.get("line", 0), w.get("message", "")])
    return found, (None if line is None else canary == 0)


CACHE_DAYS = 14
TOOLS = ("tools/lint/qmllint.py", "tools/lint/backend_qmltypes.py")
TREES = ("desktop/qml", "desktop/src")
QMLLINT_DEFAULT = re.compile(r'^QMLLINT\s*=\s*os\.environ\.get\("QMLLINT",\s*"([^"]+)"\)\s*$', re.M)
BIN = os.path.dirname(os.path.realpath(__file__))
WHEELS = os.path.expanduser("~/.cache/ost-agents/shared/qt610/lib/python3.14/site-packages/PySide6/qmllint")
BOX_WAIT_S = int(os.environ.get("QML_DELTA_BOX_WAIT_S", "300"))
LINES_SHOWN = 20


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def tool_at(path):
    """The qmllint at path, named exactly: [path, real path, --version's exit, its output, SHA-256], or None."""
    try:
        real = os.path.realpath(path)
        v = subprocess.run([real, "--version"], capture_output=True, text=True, timeout=60)
        return [path, real, v.returncode, v.stdout.strip(), sha256_file(real)]
    except (OSError, subprocess.SubprocessError):
        return None


def tree_says(top):
    """What this tree's lint says (as on disk): {"never": [categories], "cut": [files], "version": the
    baseline's qmllint, "files": its counts, "default": the path of its plain QMLLINT line or None}."""
    code = ("import json,sys; sys.dont_write_bytecode = True; sys.path.insert(0, sys.argv[1]); import qmllint; "
            "print(json.dumps([sorted(getattr(qmllint, 'NEVER', ())), sorted(getattr(qmllint, 'CUT_SHORT_ALLOWED', ()))]))")
    lint = os.path.join(top, "tools", "lint")
    r = subprocess.run([sys.executable, "-I", "-c", code, lint], capture_output=True, text=True)
    if r.returncode != 0:
        raise LintFailed("tools/lint/qmllint.py can't be read: " + (r.stderr.strip().splitlines() or ["no message"])[-1])
    never, cut = json.loads(r.stdout.strip().splitlines()[-1])
    try:
        with open(os.path.join(lint, "qmllint-baseline.json"), encoding="utf-8") as f:
            b = json.load(f)
    except FileNotFoundError:
        b = {}
    with open(os.path.join(lint, "qmllint.py"), encoding="utf-8") as f:
        m = QMLLINT_DEFAULT.search(f.read())
    return {"never": never, "cut": cut, "version": b.get("qmllint"), "files": b.get("files", {}), "default": m.group(1) if m else None}


def is_version(tool, version):
    """True when tool is the qmllint the baseline names ("qmllint 6.10.2 (Qt 6.10.2)")."""
    return bool(tool and tool[2] == 0 and tool[3] and version and version.split(" (")[0] == tool[3])


class Cache:
    """Findings kept per key (see the module comment). Every lookup is a miss and nothing is kept when
    QML_DELTA_CACHE=off, for a file outside desktop/qml, or when `on` is False."""

    def __init__(self, top, on):
        d = os.environ.get("QML_DELTA_CACHE", os.path.expanduser("~/.cache/ost-agents/qml-delta-counts"))
        self.dir = None if d == "off" else d
        self.top, self.on, self.hits, self.kept = top, on, 0, 0
        self.own = sha256_file(os.path.realpath(__file__))
        self.parts = {}
        if self.dir:
            os.makedirs(self.dir, exist_ok=True)
            self.sweep()

    def sweep(self):
        now = time.time()
        for name in os.listdir(self.dir):
            p = os.path.join(self.dir, name)
            try:
                age = now - os.stat(p).st_mtime
                if (name.endswith(".json") and name != "box-tools.json" and age > CACHE_DAYS * 86400) or \
                        (name.startswith(".tmp-") and age > 3600):
                    os.unlink(p)
            except OSError:
                pass

    def box_tools(self):
        """The box qmllints seen before (box-tools.json)."""
        if not self.dir:
            return []
        try:
            with open(os.path.join(self.dir, "box-tools.json"), encoding="utf-8") as f:
                return [t for t in json.load(f) if isinstance(t, list) and len(t) == 5]
        except (OSError, ValueError):
            return []

    def add_box_tool(self, tool):
        if not self.dir or tool in self.box_tools():
            return
        self.write_json("box-tools.json", self.box_tools() + [tool])

    def key(self, rel, tool):
        """The key of rel's findings at HEAD with qmllint `tool`, or None when they can't be kept."""
        if not self.dir or not self.on or tool is None or not rel.startswith("desktop/qml/"):
            return None
        if not self.parts:
            for p in TREES + TOOLS:
                r = subprocess.run(["git", "rev-parse", "-q", "--verify", f"HEAD:{p}"], cwd=self.top, capture_output=True, text=True)
                self.parts[p] = r.stdout.strip() if r.returncode == 0 else "none"
        return hashlib.sha256(json.dumps(dict(self.parts, rel=rel, tool=tool, self=self.own), sort_keys=True).encode()).hexdigest()

    def get(self, key):
        if key is None:
            return None
        p = os.path.join(self.dir, key + ".json")
        try:
            with open(p, encoding="utf-8") as f:
                e = json.load(f)
            found, short = [[str(c), int(n), str(m)] for c, n, m in e["found"]], e["short"]
        except (OSError, ValueError, KeyError, TypeError):
            return None
        try:
            os.utime(p)
        except OSError:
            pass
        self.hits += 1
        return found, short

    def write_json(self, name, value):
        tmp = None
        try:
            fd, tmp = tempfile.mkstemp(prefix=".tmp-", dir=self.dir)
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                json.dump(value, f)
            os.replace(tmp, os.path.join(self.dir, name))
            tmp = None
            return True
        except OSError:
            return False
        finally:
            if tmp and os.path.exists(tmp):
                os.unlink(tmp)

    def put(self, key, value):
        if key is not None and self.write_json(key + ".json", {"found": value[0], "short": value[1]}):
            self.kept += 1


def committed(top):
    """True when desktop/qml, desktop/src and tools/lint hold only what HEAD holds (Python bytecode aside):
    nothing changed, untracked or ignored there."""
    r = subprocess.run(["git", "status", "--porcelain", "--untracked-files=all", "--ignored", "--", *TREES, "tools/lint"],
                       cwd=top, capture_output=True, text=True)
    if r.returncode != 0:
        return False
    return not [ln for ln in r.stdout.splitlines() if "__pycache__/" not in ln and not ln.endswith(".pyc")]


BOX = r'''
import hashlib, json, os, subprocess, sys, tempfile
jobs = json.load(open(sys.argv[1]))
here = os.path.dirname(os.path.abspath(__file__))
scratch = tempfile.mkdtemp(dir=here)
def sha(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""): h.update(b)
    return h.hexdigest()
for side in sorted({s for s, _ in jobs}):
    tree = os.path.join(here, side)
    try:
        q = subprocess.run([sys.executable, "-I", "-c", "import sys; sys.path.insert(0, sys.argv[1]); import qmllint; print(qmllint.QMLLINT)",
                            os.path.join(tree, "tools", "lint")], capture_output=True, text=True, timeout=120)
        path = q.stdout.strip().splitlines()[-1]
        real = os.path.realpath(path)
        v = subprocess.run([real, "--version"], capture_output=True, text=True, timeout=60)
        tool = [path, real, v.returncode, v.stdout.strip(), sha(real)]
    except Exception as e:
        tool = None
        print("QDBOX-NOTE", side, "no qmllint:", repr(e)[:200], flush=True)
    print("QDBOX-TOOL", side, json.dumps(tool), flush=True)
for side, rel in jobs:
    try:
        r = subprocess.run([sys.executable, "-I", os.path.join(here, "wrap.py"), os.path.join(here, side), rel, scratch, "[]"],
                           capture_output=True, text=True, timeout=1200)
        out = json.loads(r.stdout) if r.returncode == 0 else {"error": {"exit": r.returncode, "stderr": (r.stderr or "").strip()[-600:]}}
    except Exception as e:
        out = {"error": {"exit": -1, "stderr": repr(e)[:600]}}
    print("QDBOX", side, rel, json.dumps(out), flush=True)
'''


def box_findings(top, files, tmp):
    """({file: (findings, cut short)}, the box's qmllint, the box, why not) for files, judged on one build box
    through boxcheck.sh's priority path (the merge loop's checks' way: before the queued builds, bookings
    respected). ({}, None, box, why) when no box started it within BOX_WAIT_S."""
    jobs = [("head", f) for f in files]
    stage = os.path.join(tmp, "box")
    os.makedirs(stage)
    paths = TREES + ("tools/lint",)
    for p in paths:
        if os.path.isdir(os.path.join(top, p)):
            shutil.copytree(os.path.join(top, p), os.path.join(stage, "head", p),
                            ignore=shutil.ignore_patterns("__pycache__", "*.pyc"), symlinks=True)
    for name, text in (("wrap.py", WRAP), ("box.py", BOX), ("jobs.json", json.dumps([list(j) for j in jobs]))):
        with open(os.path.join(stage, name), "w", encoding="utf-8") as f:
            f.write(text)
    tgz = subprocess.run(["tar", "-czf", "-", "-C", stage, "."], capture_output=True, check=True).stdout
    script = os.path.join(tmp, "qml-delta-box.sh")
    with open(script, "w", encoding="utf-8") as f:
        f.write("#!/bin/bash\n# qml-delta's counts on a build box (bin/qml-delta): its trees come with it.\nset -u\n"
                "d=$(mktemp -d)\ntrap 'rm -rf \"$d\"' EXIT\n"
                "base64 -d > \"$d/p.tgz\" <<'QDEOF'\n" + base64.encodebytes(tgz).decode() + "QDEOF\n"
                "tar -xzf \"$d/p.tgz\" -C \"$d\" && cd \"$d\" && python3 -I box.py jobs.json\n")
    boxcheck = os.environ.get("QML_DELTA_BOXCHECK", os.path.join(os.path.dirname(BIN), "boxcheck.sh"))
    env = dict(os.environ)
    env.pop("QMLLINT", None)  # (the laptop's stand-in means nothing on a box)
    env.pop("BOXCHECK_FALLBACK", None)
    limit = 600 + 60 * len(jobs)
    out, err, started = [], [], threading.Event()
    try:
        p = subprocess.Popen([boxcheck, "any", str(limit), script], stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             stdin=subprocess.DEVNULL, text=True, env=env)
    except OSError as e:
        return {}, None, "", f"{boxcheck} couldn't start: {e}"

    def read(stream, into, watch):
        for ln in stream:
            into.append(ln.rstrip("\n"))
            if watch and ln.startswith("boxcheck: on "):
                started.set()
    ts = [threading.Thread(target=read, args=(p.stdout, out, False), daemon=True),
          threading.Thread(target=read, args=(p.stderr, err, True), daemon=True)]
    for t in ts:
        t.start()
    why = ""
    try:
        end = time.time() + BOX_WAIT_S
        while not started.is_set() and p.poll() is None and time.time() < end:
            started.wait(1)
        if not started.is_set() and p.poll() is None:
            why = f"no build box started it within {BOX_WAIT_S} s"
            p.terminate()  # (boxcheck.sh takes itself off the priority list)
        p.wait()
    finally:
        if p.poll() is None:  # (TERM to qml-delta: boxcheck.sh's own stop takes its job off the box, read back)
            p.terminate()
            try:
                p.wait(90)
            except subprocess.TimeoutExpired:
                p.kill()
                p.wait()
    for t in ts:
        t.join(5)
    box = next((ln.split("boxcheck: on ", 1)[1].strip() for ln in err if ln.startswith("boxcheck: on ")), "")
    tools, got = {}, {}
    for ln in out:
        w = ln.split(" ", 3)
        try:
            if w[0] == "QDBOX-TOOL" and len(w) >= 3:
                tools[w[1]] = json.loads(ln.split(" ", 2)[2])
            elif w[0] == "QDBOX" and len(w) == 4:
                got[(w[1], w[2])] = json.loads(w[3])
        except ValueError:
            continue
    if not got:
        tail = (err or out or ["no output"])[-1]
        return {}, None, box, why or f"boxcheck.sh ended with {p.returncode}: {tail[:200]}"
    res = {}
    for j, o in got.items():
        try:
            res[j[1]] = judge_out(o)
        except (LintFailed, NotJudged):
            continue
    return res, tools.get("head"), box, ""


NOT_CODE = re.compile(r'''"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`|//[^\n]*|/\*.*?\*/''', re.S)


def names_users(top, base, files):
    """{file: [names]}: the files right in desktop/qml not in `files` whose code uses a name whose
    desktop/qml/<name>.qml this change adds or takes away (a rename is both)."""
    came = git("diff", "--name-only", "--no-renames", "--diff-filter=AD", f"{base}...HEAD", "--", "desktop/qml/*.qml", cwd=top).splitlines()
    names = {os.path.basename(f)[:-4] for f in came if os.path.dirname(f) == "desktop/qml"}
    names = sorted(n for n in names if re.fullmatch(r"[A-Z]\w*", n))
    users = {}
    for f in git("ls-files", "--", "desktop/qml/*.qml", cwd=top).splitlines() if names else []:
        if f in files or os.path.dirname(f) != "desktop/qml" or os.path.basename(f).startswith("tst_"):
            continue
        try:
            with open(os.path.join(top, f), encoding="utf-8") as fh:
                code = NOT_CODE.sub(" ", fh.read())
        except OSError:  # (taken away on disk, not committed)
            continue
        used = [n for n in names if re.search(rf"(?<![\w.]){n}\b", code)]
        if used:
            users[f] = used
    return users


def main(argv):
    base = argv[0] if argv else "origin/main"
    here = os.path.abspath(argv[1] if len(argv) > 1 else ".")
    top = git("rev-parse", "--show-toplevel", cwd=here).strip()
    if subprocess.run(["git", "rev-parse", "-q", "--verify", f"{base}^{{commit}}"], cwd=top, capture_output=True).returncode != 0:
        print(f"qml-delta: {base!r} is no commit git knows; give one revision (the base), not a range")
        return 1
    if not os.path.exists(os.path.join(top, "tools", "lint", "qmllint.py")):
        print("qml-delta: no tools/lint/qmllint.py in this tree")
        return 0
    files = [f for f in git("diff", "--name-only", "--diff-filter=d", f"{base}...HEAD", "--", "*.qml", cwd=top).split()
             if "/tests/" not in f and not os.path.basename(f).startswith("tst_")]
    also = names_users(top, base, files)
    for f, used in also.items():
        print(f"also    {f}: not changed, but it uses {', '.join(used)}, whose own file came or went")
    files += also
    if not files:
        print("qml-delta: no QML file changed")
        return 0
    on_disk = os.path.expanduser("~/.cache/ost-agents/tmp")
    os.makedirs(on_disk, exist_ok=True)

    def _stop(sig, _frame):
        raise SystemExit(128 + sig)
    for sig in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, _stop)
    try:
        tree = tree_says(top)
    except LintFailed as e:
        print(f"qml-delta: {e}")
        return 1
    clean = committed(top)
    cache = Cache(top, clean)
    if cache.dir and not clean:
        print("qml-delta: something uncommitted, untracked or ignored in desktop/qml, desktop/src or tools/lint: "
              "findings are neither read from the cache nor kept", file=sys.stderr)
    named = (tree["version"] or "no version").split(" (")[0]
    own = tool_at(os.environ.get("QMLLINT") or tree["default"] or "/usr/lib/qt6/bin/qmllint")
    ci_path = os.environ.get("QML_DELTA_CI_QMLLINT", WHEELS)
    ci = next((t for t in (tool_at(ci_path), own) if is_version(t, tree["version"])), None)
    judged, unjudged, failed = {}, {}, {}   # by CI's version: {file: (findings, cut short)}, {file: why}
    never, never_not = {}, {}               # by the tree's own qmllint, for NEVER only

    def judge(f, tool, scratch, into, no, bad):
        k = cache.key(f, tool)
        got = cache.get(k)
        if got is None:
            try:
                got = findings(top, f, scratch, tool[0])
            except LintFailed as e:
                bad[f] = str(e)
                return
            except NotJudged as e:
                no[f] = str(e)
                return
            cache.put(k, got)
        into[f] = got

    with tempfile.TemporaryDirectory(prefix="qml-delta-", dir=on_disk) as tmp:
        scratch = os.path.join(tmp, "s")
        os.makedirs(scratch)
        if tree["default"] is None:
            unjudged = dict.fromkeys(files, "tools/lint/qmllint.py's QMLLINT line isn't the plain form")
        elif ci:
            for f in files:
                judge(f, ci, scratch, judged, unjudged, failed)
        else:
            why = f"the baseline is {named}'s and this machine has none: {ci_path}"
            on_box(top, files, tmp, cache, tree["version"], why, judged, unjudged)
        if tree["never"] and tree["default"] and own is not ci and not is_version(own, tree["version"]):
            for f in files:
                if own is None:
                    never_not[f] = "no qmllint of this machine's own"
                else:
                    judge(f, own, scratch, never, never_not, never_not)
    if cache.dir:
        print(f"qml-delta: {cache.hits} file(s)' findings from the cache, {cache.kept} kept", file=sys.stderr)
    return report(files, len(also), tree, named, own, judged, unjudged, failed, never, never_not)


def on_box(top, files, tmp, cache, version, why, judged, unjudged):
    """The files judged by a build box's qmllint of CI's version, into judged; the others, with why, into unjudged."""
    for t in cache.box_tools():
        for f in files:
            if f not in judged and is_version(t, version) and (got := cache.get(cache.key(f, t))):
                judged[f] = got
    todo = [f for f in files if f not in judged and f.startswith("desktop/qml/")]
    if todo and os.environ.get("QML_DELTA_BOX", "on") != "off":
        fd = os.open(os.environ.get("QML_DELTA_BOX_LOCK", os.path.join(os.path.dirname(BIN), "qml-delta-box.lock")),
                     os.O_WRONLY | os.O_CREAT | os.O_APPEND, 0o644)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            res, tool, box, no = box_findings(top, todo, tmp)
            if res and not is_version(tool, version):
                res, no = {}, f"{box or 'the build box'} has {tool[3] if tool and tool[3] else 'no qmllint'}"
            for f, got in res.items():
                judged[f] = got
                cache.add_box_tool(tool)
                cache.put(cache.key(f, tool), got)
            why += "; " + (no or f"{box} gave no report for it")
        except BlockingIOError:
            why += "; another qml-delta is in the build boxes' priority path"
        finally:
            os.close(fd)
    for f in files:
        if f not in judged:
            unjudged[f] = why


def report(files, also, tree, named, own, judged, unjudged, failed, never, never_not):
    """Prints the verdict, its last line in one sentence; the exit code (0, 1 red, 2 not judged)."""
    rises, short, no_canary = 0, 0, 0
    for f in files:
        in_ci = os.path.dirname(f) == "desktop/qml"
        if f in judged:
            found, cut = judged[f]
            allowed = tree["files"].get(f, {})
            now = {}
            for c, line, msg in found:
                now.setdefault(c, []).append((line, msg))
            for c in sorted(set(now) | set(allowed)):
                n, may = len(now.get(c, [])), 0 if c in tree["never"] else allowed.get(c, 0)
                if n > may and not in_ci and c not in tree["never"]:
                    print(f"note    {f}: [{c}] {n}; CI's lint doesn't read this file, so no baseline applies")
                elif n > may:
                    rises += 1
                    print(f"RISES   {f}: [{c}] {n}, the baseline allows {may}")
                    if n <= LINES_SHOWN:
                        for line, msg in now[c]:
                            print(f"          {f}:{line}: {msg}")
                elif n < may:
                    print(f"lower   {f}: [{c}] {n}, the baseline allows {may}")
            if cut is None:
                no_canary += 1
                print(f"note    {f}: no canary in this tree; a file qmllint stops analysing part-way would go unseen")
            elif cut and in_ci and f not in tree["cut"]:
                short += 1
                print(f"CUT SHORT {f}: qmllint stopped analysing it part-way (its canary finding is missing); "
                      "rewrite the construct, as tools/lint/qmllint.py says")
        if f in never:
            found, cut = never[f]
            for c, line, msg in found:
                if c in tree["never"]:
                    rises += 1
                    print(f"RISES   {f}:{line}: [{c}] {msg} ({own[3]}; no baseline may allow it)")
            if cut and not (f in judged and judged[f][1]):
                print(f"note    {f}: {own[3]} stopped analysing it part-way: {', '.join(tree['never'])} unseen after that")
    for f, why in failed.items():
        print(f"NO REPORT {f}: {why}")
    for f, why in unjudged.items():
        print(f"NOT JUDGED with CI's version: {f} ({why})")
    for f, why in never_not.items():
        print(f"NOT JUDGED for {', '.join(tree['never'])}: {f} ({why})")
    red = [w for n, w in ((rises, f"{rises} rise(s)"), (short, f"{short} cut short"), (len(failed), f"{len(failed)} without a report")) if n]
    kind = f"QML file(s) ({also} of them not changed)" if also else "changed QML file(s)"
    words = []
    if red:
        words.append("RED: " + ", ".join(red))
    if unjudged:
        words.append(f"NOT JUDGED with CI's version ({named}): {len(unjudged)} of {len(files)} {kind}")
    if never_not:
        words.append(f"NOT JUDGED for {', '.join(tree['never'])}: {len(never_not)} of {len(files)}")
    if judged:
        words.append(f"{len(judged)} of {len(files)} {kind} judged with CI's version ({named}) against the baseline"
                     + ("" if red else ": nothing above it"))
    if never:
        words.append(f"{len(never)} for {', '.join(tree['never'])} with {own[3]}")
    print("qml-delta: " + "; ".join(words))
    return 1 if red else (2 if unjudged or never_not else 0)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
