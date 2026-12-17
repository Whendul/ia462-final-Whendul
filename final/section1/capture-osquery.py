"""Run from final/section1 with python3 capture-osquery.py baseline or after."""

import difflib
import json
import re
import subprocess
import sys
from pathlib import Path


queries = {
    "users": "SELECT uid, gid, CASE WHEN shell IN ('/bin/bash','/bin/sh','/usr/sbin/nologin','/bin/false') THEN shell ELSE 'other' END AS shell FROM users ORDER BY uid, gid, shell;",
    "authorized_keys": "SELECT k.uid, k.algorithm, sha256(k.key) AS key_digest FROM users AS u JOIN authorized_keys AS k ON u.uid = k.uid ORDER BY k.uid, key_digest;",
    "suid_bin": "SELECT CASE WHEN path LIKE '/home/%' OR path LIKE '/mnt/%' THEN sha256(path) ELSE path END AS binary_path, permissions FROM suid_bin ORDER BY binary_path;",
    "hash": "SELECT path, sha256 FROM hash WHERE path IN ('/etc/passwd','/etc/shadow','/etc/sudoers') ORDER BY path;",
    "kernel_modules": "SELECT name, size FROM kernel_modules ORDER BY name;",
    "listening_ports": "SELECT DISTINCT port, protocol, family FROM listening_ports WHERE port > 0 ORDER BY port, protocol, family;",
    "logged_in_users": "SELECT type, tty, time FROM logged_in_users ORDER BY type, tty, time;",
}


def collect(sql):
    result = subprocess.run(
        ["sudo", "/usr/bin/osqueryi", "--json", sql],
        text=True, check=True, stdout=subprocess.PIPE, timeout=120
    )
    return json.loads(result.stdout)


def capture(mode):
    hunt = Path("hunt.sql")
    baseline = Path("osquery-baseline.txt")
    after = Path("osquery-after.txt")
    diff = Path("osquery-diff.txt")
    files = {name: Path(f"osquery-{name}.txt") for name in queries}
    sql = "\n\n".join(queries.values()) + "\n"
    if mode == "baseline":
        targets = [hunt, baseline, *files.values()]
    else:
        if not baseline.is_file() or not hunt.is_file() or hunt.read_text() != sql:
            sys.exit("Missing baseline or changed hunt.sql. Check the section1 folder.")
        targets = [after, diff]
    for path in targets:
        if path.exists():
            sys.exit(f"{path} already exists. No files changed.")

    data = {name: collect(query) for name, query in queries.items()}
    hashed = {r["path"] for r in data["hash"] if re.fullmatch(r"[0-9a-fA-F]{64}", r["sha256"])}
    if hashed != {"/etc/passwd", "/etc/shadow", "/etc/sudoers"}:
        sys.exit("Could not verify all three file hashes. No files saved.")
    if not data["users"] or not data["suid_bin"]:
        sys.exit("users or suid_bin returned no rows. Check osquery before continuing.")

    outputs = {}
    combined = []
    for name, rows in data.items():
        lines = sorted(json.dumps(r, sort_keys=True) for r in rows) or ["[]"]
        if mode == "baseline":
            outputs[files[name]] = "".join(line + "\n" for line in lines)
        combined.extend(f"{name}\t{line}\n" for line in lines)
    if mode == "baseline":
        outputs[hunt] = sql
        outputs[baseline] = "".join(combined)
    else:
        outputs[after] = "".join(combined)
        outputs[diff] = "".join(difflib.unified_diff(
            baseline.read_text().splitlines(keepends=True), combined,
            fromfile=str(baseline), tofile=str(after), n=0
        ))
    for path, content in outputs.items():
        with path.open("x", encoding="utf-8") as out:
            out.write(content)
    for name, rows in data.items():
        print(f"{len(rows):5}  {files[name] if mode == 'baseline' else name}")
    for path in targets[:2]:
        print(f"{path.stat().st_size:5} bytes  {path}")


if __name__ == "__main__":
    if sys.argv[1:] not in (["baseline"], ["after"]):
        sys.exit("Usage: python3 capture-osquery.py baseline|after")
    capture(sys.argv[1])
