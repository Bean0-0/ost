#!/usr/bin/env python3
"""Processor and clock time until OST's first state line, and the processor time of 3 s at rest after it, both builds in turn."""
import os, resource, shutil, signal, statistics, subprocess, tempfile, time
def run(binary, lang):
    d = tempfile.mkdtemp(dir=os.getcwd(), prefix="cost-")
    for s in "ckdsr":
        os.mkdir(f"{d}/{s}", 0o700)
    os.mkdir(f"{d}/c/ost", 0o700)
    open(f"{d}/c/ost/desktop.json", "w").write('{"regionalFollowOs":"false","appLanguage":"%s"}' % lang)
    # The made-up table, so that none waits for the network.
    if os.path.isdir("cost-i18n"):
        shutil.copytree("cost-i18n", f"{d}/k/ost/i18n")
    env = dict(os.environ, HOME=d, XDG_CONFIG_HOME=f"{d}/c", XDG_CACHE_HOME=f"{d}/k", XDG_DATA_HOME=f"{d}/d", XDG_STATE_HOME=f"{d}/s", XDG_RUNTIME_DIR=f"{d}/r", OST_NO_KEYRING="1",
               QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", QTWEBENGINE_DISABLE_SANDBOX="1", BROWSER="/bin/true", LC_ALL="en_US.UTF-8", RUST_LOG="info")
    open(f"{d}/cmds", "w").close()
    log = open(f"{d}/log", "wb")
    t = time.monotonic()
    p = subprocess.Popen([f"./{binary}", f"--rc-commands={d}/cmds", f"--shots={d}"], env=env, stdout=log, stderr=log, stdin=subprocess.DEVNULL)
    def cpu():
        f = open(f"/proc/{p.pid}/stat").read().rsplit(")", 1)[1].split()
        return (int(f[11]) + int(f[12])) * 1000 / os.sysconf("SC_CLK_TCK")
    while b"RC state" not in open(f"{d}/log", "rb").read() and p.poll() is None and time.monotonic() - t < 60:
        time.sleep(.01)
    if p.poll() is not None:
        print("COST ended early", open(f"{d}/log").read()[-300:]); return None
    start, used = (time.monotonic() - t) * 1000, cpu()
    time.sleep(3)
    rest = cpu() - used
    p.send_signal(signal.SIGTERM)
    try: p.wait(15)
    except subprocess.TimeoutExpired: p.kill(); p.wait()
    shutil.rmtree(d, ignore_errors=True)
    return start, used, rest
for lang in ("ar-sa", "en-us"):
    v = {"new": [], "old": []}
    for i in range(13):
        for b in (("new", "old") if i % 2 else ("old", "new")):
            r = run(b, lang)
            if r and i: v[b].append(r)
    for b, x in v.items():
        print(f"COST {lang} {b} n={len(x)}", *(f"{name} median {statistics.median(c):.0f} ({min(c):.0f}-{max(c):.0f}) ms" for name, c in zip(("start", "processor", "rest 3 s"), zip(*x))))
shutil.rmtree("cost-i18n", ignore_errors=True)
