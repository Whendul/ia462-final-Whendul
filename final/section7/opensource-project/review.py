"""Require a complete report and flag every new result for review."""
import json
import sys
from pathlib import Path

report = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
if report["errors"]:
    raise SystemExit(f'FAIL — scanner errors: {report["errors"]}')
metrics = report["metrics"]
target = "/target/app.py"
if metrics.get(target, {}).get("loc", 0) < 1:
    raise SystemExit("FAIL — Bandit did not scan app.py")
results = report["results"]
if int(sys.argv[2]) != int(bool(results)):
    raise SystemExit("FAIL — report and scanner exit code disagree")
totals = metrics["_totals"]
print(f'Bandit scanned {len(metrics)-1} file(s), {totals["loc"]} lines, 0 errors')
print(" | ".join(f'{key}={totals["SEVERITY." + key]}' for key in ("HIGH", "MEDIUM", "LOW")))
base = Path(__file__).resolve().parents[2]
lines = (base / "app/app.py").read_text(encoding="utf-8").splitlines()
launcher = (base / "section3/run-hardened.sh").read_text(encoding="utf-8").splitlines()
reviewed = 0
for issue in results:
    line = issue["line_number"]
    print(f'{issue["test_id"]} {issue["issue_severity"]} {issue["filename"]}:{line} — {issue["issue_text"]}')
    if (issue["test_id"] == "B104" and issue["issue_severity"] == "MEDIUM"
            and issue["filename"] == target and 0 < line <= len(lines)
            and lines[line-1].strip().startswith('serve(app, host="0.0.0.0", port=8080,')
            and any(s.strip() == '--publish "127.0.0.1:$port:8080" "$image"' for s in launcher)):
        reviewed += 1
if reviewed > 1 or reviewed != len(results):
    raise SystemExit("FAIL — unreviewed finding or changed launch configuration")
if reviewed:
    print("Reviewed B104: Section 3 publishes port 8080 on host loopback. Check actual runtime settings separately.")
print("PASS — no unreviewed findings")
