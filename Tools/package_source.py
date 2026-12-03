"""Create a clean source delivery without local build products or user settings."""
from pathlib import Path
import zipfile

root = Path(__file__).resolve().parents[1]
files = []
for folder in ["Sources", "Tests", "Config", "Resources", "Tools", "Metadata", "PeladaPitch.xcodeproj"]:
    files.extend(file for file in (root / folder).rglob("*") if file.is_file())
for name in ["REPORT.md", "IMPLEMENTATION.md", ".gitignore", "QA/run.sh", "QA/host-logic.log", "QA/static-audit.json", "QA/archive-audit.json", "QA/source-manifest.json", "QA/final-results.json"]:
    if (root / name).is_file():
        files.append(root / name)
out = root / "Artifacts/PeladaManager-Source.zip"
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as archive:
    for file in sorted(files):
        if not any(part in {"xcuserdata", ".DS_Store", "__pycache__"} for part in file.parts):
            archive.write(file, str(Path("PeladaManager") / file.relative_to(root)))
print(str(out.relative_to(root)), out.stat().st_size, "bytes")
