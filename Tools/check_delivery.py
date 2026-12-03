"""Audit the unsigned device product and record the exact shipping inputs."""
import hashlib
import json
import plistlib
import subprocess
import struct
import zlib
from pathlib import Path

root = Path(__file__).resolve().parents[1]
archive = root / "Artifacts/PeladaManager-Delivery.xcarchive"
app = archive / "Products/Applications/Pelada Manager.app"
info = plistlib.loads((app / "Info.plist").read_bytes())
needles = {"home parent": (str(Path.home().parent) + "/").encode(), "user name": Path.home().name.encode(), "qa-fixture": b"qa-fixture", "fixture team": b"Vila Verde FC", "fixture rival": b"Bola na Rua"}
hits = {label: [] for label in needles}
for file in archive.rglob("*"):
    if file.is_file():
        data = file.read_bytes()
        for label, item in needles.items():
            if item in data:
                hits[label].append(str(file.relative_to(archive)))

audit = {
    "archive": str(archive.relative_to(root)),
    "machine_traces": {k: v for k, v in hits.items() if v and k in ["home parent", "user name"]},
    "debug_fixtures_in_release": {k: v for k, v in hits.items() if v and k not in ["home parent", "user name"]},
    "bundle": info["CFBundleIdentifier"],
    "version": info["CFBundleShortVersionString"],
    "build": info["CFBundleVersion"],
    "minimumOS": info["MinimumOSVersion"],
    "deviceFamilies": info["UIDeviceFamily"],
    "cloudProvisionedSetting": info["PMCloudProvisioned"],
    "signed": (app / "_CodeSignature").exists(),
}
(root / "QA/archive-audit.json").write_text(json.dumps(audit, indent=2) + "\n")
manifest = {}
for folder in ["Sources", "Tests", "Config", "Resources", "PeladaPitch.xcodeproj", "Metadata"]:
    for file in sorted((root / folder).rglob("*")):
        if file.is_file() and "xcuserdata" not in file.parts:
            manifest[str(file.relative_to(root))] = hashlib.sha256(file.read_bytes()).hexdigest()
(root / "QA/source-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
print(json.dumps(audit, indent=2))
assert not audit["machine_traces"] and not audit["debug_fixtures_in_release"]
assert audit["deviceFamilies"] == [1, 2] and audit["minimumOS"] == "17.4"
assert audit["cloudProvisionedSetting"] == "YES" and not audit["signed"]
icon = root / "Resources/Fieldmark.xcassets/AppIcon.appiconset/Fieldmark.png"
image = subprocess.check_output(["sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "hasAlpha", str(icon)], text=True)
assert "pixelWidth: 1024" in image and "pixelHeight: 1024" in image and "hasAlpha: no" in image
png = icon.read_bytes()
offset, compressed = 8, b""
while offset < len(png):
    size = struct.unpack(">I", png[offset:offset + 4])[0]
    if png[offset + 4:offset + 8] == b"IDAT":
        compressed += png[offset + 8:offset + 8 + size]
    offset += size + 12
assert len(set(zlib.decompress(compressed))) > 32, "Icon appears empty or uniform"
print("Archive, source manifest and opaque 1024px icon: PASS")
