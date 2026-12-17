"""Insert the same Bandit step in both Section 5 copies after local validation."""
from pathlib import Path

root = Path(__file__).resolve().parents[3]
paths = [root / folder / "security-pipeline.yml" for folder in (".github/workflows", "final/section5")]
texts = [p.read_text(encoding="utf-8") for p in paths]
anchor = "      - name: Save the tested image\n"
step = """      - name: Build Bandit and scan the Flask source
        run: |
          bash final/section7/opensource-project/build.sh
          bash final/section7/opensource-project/run.sh
"""
if texts[0] != texts[1] or texts[0].count(anchor) != 1:
    raise SystemExit("No edits. Compare both Section 5 workflow copies and locate the image save step.")
if step in texts[0]:
    print("Bandit is already connected.")
elif "section7/opensource-project" in texts[0]:
    raise SystemExit("No edits. Review the existing Section 7 reference.")
else:
    for p in paths:
        data = p.read_bytes()
        eol = b"\r\n" if b"\r\n" in data else b"\n"
        marker = anchor.encode().replace(b"\n", eol)
        p.write_bytes(data.replace(marker, step.encode().replace(b"\n", eol) + marker))
        print("Updated", p.relative_to(root))
