"""Keep readable XCTest captures and a compact, honest QA history."""
import json
import re
import shutil
from pathlib import Path

root = Path(__file__).resolve().parents[1]
rows = []
for summary in sorted((root / "QA").glob("*/summary.json")):
    if not summary.stat().st_size:
        continue
    data = json.loads(summary.read_text())
    run = summary.parent
    rows.append({
        "run": str(run.relative_to(root)),
        "device": data.get("devicesAndConfigurations", [{}])[0].get("device", {}).get("modelName"),
        "os": data.get("devicesAndConfigurations", [{}])[0].get("device", {}).get("osVersion"),
        "result": data.get("result"),
        "total": data.get("totalTestCount"),
        "passed": data.get("passedTests"),
        "failed": data.get("failedTests"),
        "skipped": data.get("skippedTests"),
        "warnings": data.get("runtimeWarnings", []),
        "failedCases": [item.get("testName") for item in data.get("testFailures", [])],
    })
    manifest = run / "Attachments/manifest.json"
    if manifest.exists():
        for group in json.loads(manifest.read_text()):
            for item in group.get("attachments", []):
                name = item.get("suggestedHumanReadableName", "")
                match = re.match(r"((?:\d\d[a-z]?-|locale-).*?)_\d+_[A-Fa-f0-9-]+\.png$", name)
                if match:
                    folder = run / "Screenshots"
                    folder.mkdir(exist_ok=True)
                    shutil.copy2(run / "Attachments" / item["exportedFileName"], folder / (match[1] + ".png"))
result = {
    "runs": rows,
    "authenticated_cloudkit_end_to_end": "Not tested: publisher provisioning and two iCloud accounts required.",
    "distribution_archive_signed": False,
}
(root / "QA/final-results.json").write_text(json.dumps(result, indent=2) + "\n")
print(json.dumps(result, indent=2))
