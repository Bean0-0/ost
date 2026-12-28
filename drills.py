# SPDX-FileCopyrightText: Copyright the OST contributors
# SPDX-License-Identifier: MIT
"""in: the drills into src/api/scheduled.rs, each behind DRILL=<id>; back: the file as it was."""
import pathlib
import sys

F = pathlib.Path("src/api/scheduled.rs")
K = pathlib.Path("scheduled.rs.kept")
A = """            let client = renew().await?;
            if !still() {
"""
B = """            let drill = std::env::var("DRILL").unwrap_or_default();
            let client = if drill == "old" {
                client.detached()
            } else {
                renew().await?
            };
            if !still() && drill != "late" {
"""
if sys.argv[1] == "back":
    F.write_text(K.read_text())
    K.unlink()
    sys.exit(0)
t = F.read_text()
if t.count(A) != 1:
    sys.exit("the drill's place is there %d times" % t.count(A))
K.write_text(t)
F.write_text(t.replace(A, B))
print("drills in place")
