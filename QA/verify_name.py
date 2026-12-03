"""Verify the display identity in an already built iOS application."""
import json
import plistlib
import sys
import re
import xml.etree.ElementTree as ET
from pathlib import Path

app = Path(sys.argv[1]).resolve()
project = Path(__file__).resolve().parents[1]
expected = b"Betapelado"
locales = ("en", "en-US", "en-GB", "en-CA", "en-AU", "pt-BR", "es", "de", "fr", "fr-CA",
           "it", "nl", "ja", "ko", "sv", "da", "nb", "fi")
metadata_locales = ("en", "pt-BR", "es", "de", "fr", "it")
source = json.loads((project / "Resources/Localizable.xcstrings").read_text())["strings"]
permissions = json.loads((project / "Resources/InfoPlist.xcstrings").read_text())["strings"]
template_profiles = set(re.findall(r'Profile\(key: "(cup_[a-z]+)"', (project / "Sources/League.swift").read_text()))
roles = {"gk", "def", "mid", "fwd"}
assert len(template_profiles) == 8
assert all(set(value["localizations"]) == set(locales) for value in source.values())


# Product names and established loanwords may legitimately match the US English spelling.
shared_words = {
    "de": {"widgets", "minute", "position", "pause", "formation", "moderation", "notice", "ok", "widget_name"},
    "fr": {"widgets", "club", "minutes", "minute", "pause", "league_points", "league_points_line", "notice", "ok", "widget_name"},
    "fr-CA": {"widgets", "club", "minutes", "minute", "pause", "league_points", "league_points_line", "notice", "ok", "widget_name"},
    "it": {"club", "minutes", "assist", "notice", "ok", "widget_name"},
    "pt-BR": {"widgets", "minutes", "league_points_line", "notice", "ok", "widget_name"},
    "es": {"widgets", "club", "minutes", "league_points_line", "notice", "ok", "widget_name"},
    "nl": {"week_one", "widgets", "club", "minutes", "assist", "team", "league_club_count", "assists", "notice", "widget_name"},
    "ja": {"notice", "ok", "widget_name"},
    "ko": {"notice", "widget_name"},
    "sv": {"minutes", "position", "assist", "formation", "notice", "ok", "widget_name"},
    "da": {"widgets", "minutes", "position", "formation", "moderation", "notice", "ok", "widget_name"},
    "nb": {"minutes", "notice", "ok", "widget_name"},
    "fi": {"minutes", "notice", "ok", "widget_name"},
}
format_token = re.compile(r"%(?:[0-9]+\$)?[@d]")
for key, entry in source.items():
    values = {language: unit["stringUnit"]["value"] for language, unit in entry["localizations"].items()}
    english = values["en-US"]
    assert values["en"] == english
    assert all(format_token.findall(value) == format_token.findall(english) for value in values.values()), key
    for language, allowed in shared_words.items():
        assert values[language] != english or key in allowed, (language, key, "untranslated English")


def plist(path):
    with path.open("rb") as stream:
        return plistlib.load(stream)


def exact(value):
    return isinstance(value, str) and value.encode("utf-8") == expected


for bundle, identifier in [(app, "com.peladamanager.app"),
                           (app / "PlugIns/ViraBoard.appex", "com.peladamanager.app.board")]:
    info = plist(bundle / "Info.plist")
    assert info["CFBundleIdentifier"] == identifier, identifier
    assert exact(info["CFBundleDisplayName"]) and exact(info["CFBundleName"]), identifier
    for language in locales:
        resources = bundle / (language + ".lproj")
        strings = plist(resources / "InfoPlist.strings")
        assert set(strings) == set(permissions), (identifier, language, "permission key mismatch")
        assert exact(strings["CFBundleDisplayName"]), (identifier, language, strings)
        for key in permissions:
            assert strings[key] == permissions[key]["localizations"][language]["stringUnit"]["value"], (language, key)
        visible = plist(resources / "Localizable.strings")
        assert set(visible) == set(source), (identifier, language, "UI key mismatch")
        for key, entry in source.items():
            value = entry["localizations"][language]["stringUnit"]["value"]
            assert visible[key] == value and value, (identifier, language, key)
        assert all(visible[key] for key in template_profiles | roles)
        for key in ("notice", "widget_name"):
            assert exact(visible[key]), (identifier, language, key)
        print(f"{identifier} {language}: {strings['CFBundleDisplayName']}")

info = plist(app / "Info.plist")
assert info["UIDeviceFamily"] == [1, 2]
assert info["UILaunchStoryboardName"] == "LaunchScreen"
storyboard = app / "LaunchScreen.storyboardc"
assert any(path.suffix == ".nib" for path in storyboard.iterdir()), storyboard
assert any(expected in path.read_bytes() for path in storyboard.iterdir() if path.is_file()), storyboard
label = ET.parse(project / "Resources/LaunchScreen.storyboard").find(".//label")
assert label is not None and exact(label.attrib.get("text")), label
for language in metadata_locales:
    assert exact(json.loads((project / "Metadata" / (language + ".json")).read_text())["name"]), language
assert not (app / "Watch").exists()
print(f"Application and widget each ship {len(source)} localized keys, {len(permissions)} permission/identity keys, and 8 template profiles in {len(locales)} resource locales.")
print("Format placeholders and English carryovers verified. Launch storyboard and six existing store metadata titles verified.")
print("This application has no watchOS bundle.")
