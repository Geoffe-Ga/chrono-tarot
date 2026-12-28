"""Tests for the archive guard, run by pytest from scripts/check-all.sh.

The guard's inspection runs on any directory shaped like an ``.xcarchive``, so
these tests build one in a temporary directory: property lists written with
plistlib, and a stand-in watch binary made as a sparse file, so a 60 MB app
costs no disk and nothing large is committed. Every failure the guard exists
to catch is built here and must fail with its own message (REL-10, NFR-4).

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import json
import os
import plistlib
import shutil
import subprocess
import sys
from pathlib import Path

# pytest puts scripts/ci, the directory above this test package, on sys.path.
import archive_guard

ROOT = Path(__file__).resolve().parents[3]
SCRIPT = ROOT / "scripts" / "archive-guard.sh"
BUNDLE_ID = "com.example.ChronoTarot"
WATCH_ID = f"{BUNDLE_ID}.watchkitapp"
WATCH_APP = "ChronoTarot Watch App.app"
WIDGETS_APPEX = "ChronoTarot Widgets.appex"
WIDGETS_ID = f"{BUNDLE_ID}.watchkitapp.widgets"
WIDGET_EXTENSION_POINT = "com.apple.widgetkit-extension"
NO_WIDGETS = "archive-guard: the widget extension is not embedded in the watch app's PlugIns/ (docs/adr/0028)"
# The networking names the guard looks for, written out here so the test does
# not take them from the code it checks (non-negotiable 2).
NETWORKING = ("Network.framework", "WatchConnectivity.framework", "NSURLSession", "NSURLConnection")
NOT_EMBEDDED = "archive-guard: watch app not embedded in ChronoTarot.app/Watch/"
MISSING_CONTAINER = "archive-guard: container ChronoTarot.app missing from archive"
DEVELOPMENT_PACK = (
    "archive-guard: the watch app holds DevelopmentDecks/, the placeholder packs only Debug builds may bundle "
    "(docs/adr/0016)"
)
DEVELOPMENT_IN_DECKS = (
    "archive-guard: Decks/ holds a development pack ({packs}); it is placeholder content, never a real deck "
    "(docs/adr/0016)"
)
# The packs the repository generates, which only Debug builds bundle: the free
# one and the premium one (docs/adr/0016, docs/adr/0030).
DEVELOPMENT_PACKS = ("development", "premium-test")
NO_REAL_DECK = (
    "archive-guard: the watch app holds no real deck pack in Decks/; a Release needs at least one (docs/adr/0016)"
)
# The Debug-only launch argument, written out here so the test does not take it
# from the code it checks (QE-8).
UI_TEST_HOOK = "-ChronoTarotUITestFailFirstDeckLoad"
HOLD_REVEAL_HOOK = "-ChronoTarotUITestHoldReveal"
IN_MEMORY_JOURNAL_HOOK = "-ChronoTarotUITestInMemoryJournal"
REVERSED_JOURNAL_HOOK = "-ChronoTarotUITestReversedJournalEntry"
REDUCE_MOTION_HOOK = "-ChronoTarotUITestReduceMotion"
OPEN_ON_HOOK = "-ChronoTarotUITestOpenOn"
OWN_PREMIUM_HOOK = "-ChronoTarotUITestOwnPremiumTestDeck"
STOREKIT_HOOK = "-ChronoTarotUITestStoreKit"
UI_TEST_HOOKS = (
    UI_TEST_HOOK,
    HOLD_REVEAL_HOOK,
    IN_MEMORY_JOURNAL_HOOK,
    REVERSED_JOURNAL_HOOK,
    REDUCE_MOTION_HOOK,
    OPEN_ON_HOOK,
    OWN_PREMIUM_HOOK,
    STOREKIT_HOOK,
)
# The Debug-only type that says a deck is owned, written out for the same reason.
FAKE_ENTITLEMENTS = "FakeEntitlementProvider"
# 60 MB in decimal megabytes, written out here so the test does not take the
# budget from the code it checks.
SIXTY_MB = 60_000_000
SPARSE_BYTES = 10_000_000
# What each bundle's privacy manifest must say (NFR-6), written out for the
# same reason: the app keeps its settings in the App Group's defaults (1C8F.1)
# and reads its own, where they used to live (CA92.1); the widget extension
# uses no required-reason API.
PRIVACY_MANIFEST = "PrivacyInfo.xcprivacy"
USER_DEFAULTS_USE = {
    "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
    "NSPrivacyAccessedAPITypeReasons": ["1C8F.1", "CA92.1"],
}
WIDGETS_PRIVACY: dict[str, object] = {
    "NSPrivacyTracking": False,
    "NSPrivacyTrackingDomains": [],
    "NSPrivacyCollectedDataTypes": [],
    "NSPrivacyAccessedAPITypes": [],
}
WATCH_PRIVACY: dict[str, object] = {**WIDGETS_PRIVACY, "NSPrivacyAccessedAPITypes": [USER_DEFAULTS_USE]}
USAGE_ERROR = 2
# "Usage:" and one line per mode.
USAGE_LINES = 3


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def write_plist(path: Path, values: dict[str, object]) -> None:
    """Write a binary property list, the format Xcode puts in a built bundle."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as stream:
        plistlib.dump(values, stream, fmt=plistlib.FMT_BINARY)


def make_archive(tmp_path: Path, *, watch_bytes: int = 4096, bundle_id: str = BUNDLE_ID) -> Path:
    """A well-formed archive: the stub container with the watch app embedded.

    The watch app's binary is sparse and sized so that the whole watch app is
    exactly ``watch_bytes`` apparent bytes.
    """
    archive = tmp_path / "ChronoTarot.xcarchive"
    write_plist(
        archive / "Info.plist",
        {"ApplicationProperties": {"ApplicationPath": "Applications/ChronoTarot.app"}, "ArchiveVersion": 2},
    )
    container = archive / "Products" / "Applications" / "ChronoTarot.app"
    write_plist(
        container / "Info.plist",
        {
            "CFBundleIdentifier": bundle_id,
            "CFBundleExecutable": "ChronoTarot",
            "ITSWatchOnlyContainer": True,
            "LSApplicationLaunchProhibited": True,
        },
    )
    # What Xcode puts in the stub besides Info.plist and Watch/: the stub
    # executable it copies from the SDK, PkgInfo, and the stub's asset catalog.
    (container / "ChronoTarot").write_bytes(b"stub")
    (container / "PkgInfo").write_bytes(b"APPL????")
    (container / "Assets.car").write_bytes(b"car")
    watch = container / "Watch" / WATCH_APP
    write_plist(
        watch / "Info.plist",
        {"CFBundleIdentifier": f"{bundle_id}.watchkitapp", "WKWatchOnly": True, "WKApplication": True},
    )
    widgets = watch / "PlugIns" / WIDGETS_APPEX
    write_plist(
        widgets / "Info.plist",
        {
            "CFBundleIdentifier": f"{bundle_id}.watchkitapp.widgets",
            "CFBundleExecutable": "ChronoTarot Widgets",
            "NSExtension": {"NSExtensionPointIdentifier": WIDGET_EXTENSION_POINT},
        },
    )
    (widgets / "ChronoTarot Widgets").write_bytes(b"widgets")
    write_plist(watch / PRIVACY_MANIFEST, WATCH_PRIVACY)
    write_plist(widgets / PRIVACY_MANIFEST, WIDGETS_PRIVACY)
    binary = watch / "ChronoTarot Watch App"
    binary.touch()
    rest = archive_guard.apparent_size(watch)
    with binary.open("r+b") as stream:
        stream.truncate(watch_bytes - rest)
    return archive


def container_of(archive: Path) -> Path:
    """The container app inside an archive."""
    return archive / "Products" / "Applications" / "ChronoTarot.app"


def watch_of(archive: Path) -> Path:
    """The embedded watch app inside an archive."""
    return container_of(archive) / "Watch" / WATCH_APP


def widgets_of(archive: Path) -> Path:
    """The widget extension the watch app embeds."""
    return watch_of(archive) / "PlugIns" / WIDGETS_APPEX


def edit_plist(path: Path, **changes: object) -> None:
    """Change keys in a property list; a value of None removes the key."""
    with path.open("rb") as stream:
        values = plistlib.load(stream)
    for key, value in changes.items():
        if value is None:
            values.pop(key, None)
        else:
            values[key] = value
    write_plist(path, values)


def failures(archive: Path, budget: int = archive_guard.BUDGET_BYTES) -> list[str]:
    """Run the inspection and return its failures."""
    return archive_guard.inspect(archive, bundle_id=BUNDLE_ID, budget=budget).failures


def run_script(*args: str) -> subprocess.CompletedProcess[str]:
    """Run scripts/archive-guard.sh as CI does, but on an archive built here."""
    return subprocess.run([str(SCRIPT), *args], capture_output=True, text=True, check=False, timeout=60)


# --- The well-formed archive -----------------------------------------------------------


def test_a_well_formed_archive_passes(tmp_path: Path) -> None:
    """The stub container with a small, watch-only app embedded passes."""
    problems = failures(make_archive(tmp_path))
    expect(problems == [], f"expected none, got {problems}")


def test_the_script_inspects_an_archive_without_xcode(tmp_path: Path) -> None:
    """``--inspect`` runs the checks on a given archive, and prints the size beside the budget."""
    result = run_script("--inspect", str(make_archive(tmp_path)), "--bundle-id", BUNDLE_ID)
    expect(result.returncode == 0, f"exit {result.returncode}: {result.stderr}")
    expect("0.00 MB (4,096 bytes) of the 60 MB budget" in result.stdout, f"stdout: {result.stdout!r}")


def test_the_bundle_id_defaults_to_the_identity_xcconfig() -> None:
    """Without --bundle-id the guard expects the identifier App/Config/Identity.xcconfig sets."""
    text = (ROOT / "App" / "Config" / "Identity.xcconfig").read_text(encoding="utf-8")
    expected = archive_guard.configured_bundle_id()
    expect(f"CHRONOTAROT_BUNDLE_ID = {expected}\n" in text, f"read {expected!r}")


# --- The container (REL-9, REL-10) -------------------------------------------------------


def test_a_missing_container_fails(tmp_path: Path) -> None:
    """An archive without ChronoTarot.app fails: the container is gone."""
    archive = make_archive(tmp_path)
    container = container_of(archive)
    container.rename(container.with_name("Other.app"))
    expect(failures(archive) == [MISSING_CONTAINER], f"got {failures(archive)}")


def test_the_script_fails_on_a_missing_container(tmp_path: Path) -> None:
    """The script exits non-zero and says why."""
    archive = make_archive(tmp_path)
    container = container_of(archive)
    container.rename(container.with_name("Other.app"))
    result = run_script("--inspect", str(archive), "--bundle-id", BUNDLE_ID)
    expect(result.returncode == 1, f"exit {result.returncode}")
    expect(MISSING_CONTAINER in result.stderr, f"stderr: {result.stderr!r}")


def test_an_archive_of_another_main_app_fails(tmp_path: Path) -> None:
    """The archive's main application must be the container, not the watch app."""
    archive = make_archive(tmp_path)
    edit_plist(archive / "Info.plist", ApplicationProperties={"ApplicationPath": "Applications/Other.app"})
    problems = failures(archive)
    expect(
        problems
        == [
            (
                "archive-guard: the archive's application is 'Applications/Other.app', "
                "expected 'Applications/ChronoTarot.app'"
            )
        ],
        f"got {problems}",
    )


def test_a_container_that_is_not_the_stub_fails(tmp_path: Path) -> None:
    """A container without the stub's Info.plist keys is a real iOS app, not the watch-only stub."""
    archive = make_archive(tmp_path)
    edit_plist(container_of(archive) / "Info.plist", ITSWatchOnlyContainer=None)
    problems = failures(archive)
    expect(
        problems == ["archive-guard: ChronoTarot.app is not the watch-only stub: ITSWatchOnlyContainer is not true"],
        f"got {problems}",
    )


def test_a_container_with_the_wrong_bundle_id_fails(tmp_path: Path) -> None:
    """The container carries the app's bundle identifier."""
    archive = make_archive(tmp_path)
    edit_plist(container_of(archive) / "Info.plist", CFBundleIdentifier="com.example.Other")
    problems = failures(archive)
    expect(
        problems
        == [f"archive-guard: ChronoTarot.app has CFBundleIdentifier 'com.example.Other', expected '{BUNDLE_ID}'"],
        f"got {problems}",
    )


def not_stub(*names: str) -> list[str]:
    """The failure for a container holding entries the stub does not."""
    message = (
        f"archive-guard: ChronoTarot.app holds {sorted(names)}, which the stub does not; "
        "it may hold only the stub and the watch app (REL-9)"
    )
    return [message]


def test_a_container_with_frameworks_fails(tmp_path: Path) -> None:
    """Frameworks in the container mean code was added to it (REL-9: no sources)."""
    archive = make_archive(tmp_path)
    (container_of(archive) / "Frameworks").mkdir()
    (container_of(archive) / "Frameworks" / "libswiftCore.dylib").write_bytes(b"code")
    expect(failures(archive) == not_stub("Frameworks"), f"got {failures(archive)}")


def test_a_container_with_a_resource_fails(tmp_path: Path) -> None:
    """A resource at the top of the container is not part of the stub."""
    archive = make_archive(tmp_path)
    (container_of(archive) / "Cards.json").write_text("{}", encoding="utf-8")
    expect(failures(archive) == not_stub("Cards.json"), f"got {failures(archive)}")


def test_a_container_with_a_second_executable_fails(tmp_path: Path) -> None:
    """Only the executable Info.plist names may sit beside it."""
    archive = make_archive(tmp_path)
    (container_of(archive) / "Helper").write_bytes(b"code")
    expect(failures(archive) == not_stub("Helper"), f"got {failures(archive)}")


def test_the_executable_is_the_one_info_plist_names(tmp_path: Path) -> None:
    """An executable whose name Info.plist does not give is not the stub's."""
    archive = make_archive(tmp_path)
    edit_plist(container_of(archive) / "Info.plist", CFBundleExecutable="Other")
    expect(failures(archive) == not_stub("ChronoTarot"), f"got {failures(archive)}")


def test_a_signed_container_passes(tmp_path: Path) -> None:
    """A signature, as a signed export adds, is part of the stub."""
    archive = make_archive(tmp_path)
    (container_of(archive) / "_CodeSignature").mkdir()
    (container_of(archive) / "_CodeSignature" / "CodeResources").write_bytes(b"sig")
    expect(failures(archive) == [], f"got {failures(archive)}")


def test_the_container_contents_are_reported(tmp_path: Path) -> None:
    """The inspection reports what the container holds, so a CI log shows the real stub."""
    report = archive_guard.inspect(make_archive(tmp_path), bundle_id=BUNDLE_ID)
    expected = ["Assets.car", "ChronoTarot", "Info.plist", "PkgInfo", "Watch"]
    expect(report.container_entries == expected, f"got {report.container_entries}")


# --- The embedded watch app (REL-10) ------------------------------------------------------


def test_a_missing_watch_directory_fails(tmp_path: Path) -> None:
    """No Watch/ directory: the embed phase is gone."""
    archive = make_archive(tmp_path)
    watch_dir = container_of(archive) / "Watch"
    watch_dir.rename(tmp_path / "Watch")
    expect(failures(archive) == [NOT_EMBEDDED], f"got {failures(archive)}")


def test_an_empty_watch_directory_fails(tmp_path: Path) -> None:
    """Watch/ with no app in it: the watch app was taken out of the embed phase."""
    archive = make_archive(tmp_path)
    watch = watch_of(archive)
    watch.rename(tmp_path / WATCH_APP)
    expect(failures(archive) == [NOT_EMBEDDED], f"got {failures(archive)}")


def test_the_script_fails_on_an_empty_watch_directory(tmp_path: Path) -> None:
    """The issue's example: the exact message, and a non-zero exit."""
    archive = make_archive(tmp_path)
    watch_of(archive).rename(tmp_path / WATCH_APP)
    result = run_script("--inspect", str(archive), "--bundle-id", BUNDLE_ID)
    expect(result.returncode == 1, f"exit {result.returncode}")
    expect(f"{NOT_EMBEDDED}\n" in result.stderr, f"stderr: {result.stderr!r}")


def test_two_watch_apps_fail(tmp_path: Path) -> None:
    """Only one watch app may be embedded."""
    archive = make_archive(tmp_path)
    write_plist(container_of(archive) / "Watch" / "Second.app" / "Info.plist", {"CFBundleIdentifier": WATCH_ID})
    problems = failures(archive)
    expect(
        problems
        == [f"archive-guard: ChronoTarot.app/Watch/ holds 2 apps, expected one: ['{WATCH_APP}', 'Second.app']"],
        f"got {problems}",
    )


def test_the_wrong_watch_bundle_id_fails(tmp_path: Path) -> None:
    """The embedded app must be ChronoTarot's watch app."""
    archive = make_archive(tmp_path)
    edit_plist(watch_of(archive) / "Info.plist", CFBundleIdentifier="com.example.Other.watchkitapp")
    problems = failures(archive)
    expect(
        problems
        == [
            (
                "archive-guard: the watch app has CFBundleIdentifier 'com.example.Other.watchkitapp', "
                f"expected '{WATCH_ID}'"
            )
        ],
        f"got {problems}",
    )


def test_a_watch_app_that_is_not_watch_only_fails(tmp_path: Path) -> None:
    """Without WKWatchOnly the watch app would need an iOS companion."""
    archive = make_archive(tmp_path)
    edit_plist(watch_of(archive) / "Info.plist", WKWatchOnly=None)
    expect(
        failures(archive) == ["archive-guard: the watch app is not watch-only: WKWatchOnly is not true"],
        f"got {failures(archive)}",
    )


def test_a_watch_app_with_a_companion_fails(tmp_path: Path) -> None:
    """A companion bundle identifier contradicts watch-only (CLAUDE.md non-negotiable 1)."""
    archive = make_archive(tmp_path)
    edit_plist(watch_of(archive) / "Info.plist", WKCompanionAppBundleIdentifier=BUNDLE_ID)
    expect(
        failures(archive) == ["archive-guard: the watch app names a companion (WKCompanionAppBundleIdentifier)"],
        f"got {failures(archive)}",
    )


def test_an_unreadable_watch_info_plist_fails(tmp_path: Path) -> None:
    """A missing or corrupt Info.plist is a failure, not a pass."""
    archive = make_archive(tmp_path)
    (watch_of(archive) / "Info.plist").write_bytes(b"not a plist")
    problems = failures(archive)
    expect(len(problems) == 1 and "cannot read" in problems[0], f"got {problems}")


# --- The deck packs (docs/adr/0016) ----------------------------------------------------------


def add_pack(watch: Path, folder: str, pack: str) -> Path:
    """A pack directory holding a deck.json, under ``folder`` in the watch app."""
    directory = watch / folder / pack
    directory.mkdir(parents=True)
    (directory / "deck.json").write_text("{}", encoding="utf-8")
    return directory


def test_a_release_archive_with_the_development_pack_fails(tmp_path: Path) -> None:
    """Placeholder art and text never reach TestFlight or the App Store."""
    archive = make_archive(tmp_path)
    add_pack(watch_of(archive), "DevelopmentDecks", "development")
    problems = failures(archive)
    expect(problems == [DEVELOPMENT_PACK], f"got {problems}")


def test_the_development_folder_fails_even_when_it_holds_no_pack(tmp_path: Path) -> None:
    """Its base text alone is placeholder content too."""
    archive = make_archive(tmp_path)
    (watch_of(archive) / "DevelopmentDecks").mkdir()
    (watch_of(archive) / "DevelopmentDecks" / "base-text.json").write_text("{}", encoding="utf-8")
    expect(failures(archive) == [DEVELOPMENT_PACK], f"got {failures(archive)}")


def test_a_pack_outside_decks_fails(tmp_path: Path) -> None:
    """A deck.json anywhere but Decks/<pack>/ is not a real pack, whatever its folder is called."""
    archive = make_archive(tmp_path)
    add_pack(watch_of(archive), "Placeholder", "development")
    problems = failures(archive)
    expect(
        problems == ["archive-guard: the watch app holds a deck pack outside Decks/: ['Placeholder/development']"],
        f"got {problems}",
    )


def add_manifest(watch: Path, pack: str, manifest: dict[str, object]) -> Path:
    """A pack under Decks/ in the watch app whose deck.json is ``manifest``."""
    directory = add_pack(watch, "Decks", pack)
    (directory / "deck.json").write_text(json.dumps(manifest), encoding="utf-8")
    return directory


def development_manifest(pack: str = "development") -> dict[str, object]:
    """A development pack's deck.json, read from the repository."""
    path = ROOT / "DevelopmentDecks" / pack / "deck.json"
    values = json.loads(path.read_text(encoding="utf-8"))
    expect(isinstance(values, dict), f"{path} is not an object")
    return dict(values)


def test_a_development_pack_copied_into_decks_fails(tmp_path: Path) -> None:
    """Copying a placeholder pack into Decks/ does not make it real: location is not the test (#100, #43)."""
    for pack in DEVELOPMENT_PACKS:
        archive = make_archive(tmp_path / pack)
        add_manifest(watch_of(archive), pack, development_manifest(pack))
        problems = failures(archive)
        expect(problems == [DEVELOPMENT_IN_DECKS.format(packs=f"['{pack}']")], f"got {problems}")
        armed = archive_guard.inspect(archive, bundle_id=BUNDLE_ID, require_real_deck=True).failures
        expect(armed[-1] == NO_REAL_DECK, f"{pack} counted as a real deck: {armed}")


def test_the_guard_knows_every_development_pack() -> None:
    """The packs it recognises are the ones the repository holds."""
    found = [pack["id"] for pack in archive_guard.development_packs()]
    expect(found == list(DEVELOPMENT_PACKS), f"got {found}")


def test_a_pack_in_decks_with_a_development_id_fails(tmp_path: Path) -> None:
    """The id alone gives it away, whatever its folder and provenance say, for either generated pack."""
    for pack in DEVELOPMENT_PACKS:
        archive = make_archive(tmp_path / pack)
        add_manifest(watch_of(archive), "renamed", {"id": pack, "provenance": {"work": "A real deck"}})
        problems = failures(archive)
        expect(problems == [DEVELOPMENT_IN_DECKS.format(packs="['renamed']")], f"{pack}: got {problems}")


def test_a_pack_in_decks_with_a_development_provenance_fails(tmp_path: Path) -> None:
    """A renamed copy still carries its provenance, and any one field of either pack's gives it away."""
    for pack in DEVELOPMENT_PACKS:
        provenance = development_manifest(pack)["provenance"]
        if not isinstance(provenance, dict):
            message = f"{pack} has no provenance"
            raise TypeError(message)
        for field_name in ("work", "source", "rights"):
            archive = make_archive(tmp_path / pack / field_name)
            copied = {"work": "A real deck", "source": "A real scan", "rights": "Public domain"}
            copied[field_name] = provenance[field_name]
            add_manifest(watch_of(archive), "renamed", {"id": "renamed", "provenance": copied})
            problems = failures(archive)
            expect(problems == [DEVELOPMENT_IN_DECKS.format(packs="['renamed']")], f"{pack} {field_name}: {problems}")


def test_a_real_pack_in_decks_is_not_the_development_pack(tmp_path: Path) -> None:
    """A pack with its own id and provenance, or a deck.json that is not an object, passes."""
    archive = make_archive(tmp_path)
    add_manifest(
        watch_of(archive),
        "waite-smith-1909",
        {"id": "waite-smith-1909", "provenance": {"work": "The Rider-Waite-Smith deck", "rights": "Public domain"}},
    )
    add_pack(watch_of(archive), "Decks", "not-an-object")
    (watch_of(archive) / "Decks" / "not-an-object" / "deck.json").write_text("[]", encoding="utf-8")
    add_pack(watch_of(archive), "Decks", "not-json")
    (watch_of(archive) / "Decks" / "not-json" / "deck.json").write_text("{", encoding="utf-8")
    problems = failures(archive)
    expect(problems == [], f"got {problems}")


def test_an_armed_guard_does_not_count_the_development_pack_as_a_real_deck(tmp_path: Path) -> None:
    """With only the development pack in Decks/, an armed guard reports both problems."""
    archive = make_archive(tmp_path)
    add_manifest(watch_of(archive), "development", development_manifest())
    problems = archive_guard.inspect(archive, bundle_id=BUNDLE_ID, require_real_deck=True).failures
    expect(problems == [DEVELOPMENT_IN_DECKS.format(packs="['development']"), NO_REAL_DECK], f"got {problems}")


def test_development_packs_that_cannot_be_read_fail_the_guard(tmp_path: Path) -> None:
    """Without every development pack to compare against, the guard cannot judge Decks/, so it fails."""
    archive = make_archive(tmp_path)
    decks = tmp_path / "DevelopmentDecks"
    problems = archive_guard.inspect(archive, bundle_id=BUNDLE_ID, development_decks=decks).failures
    expect(
        problems == [f"archive-guard: no development pack in {decks} to recognise a copy by (docs/adr/0016)"],
        f"got {problems}",
    )
    whole = {"id": "whole", "provenance": {"work": "Generated"}}
    for name, text in {
        "not-json": "{",
        "no-id": json.dumps({"provenance": whole["provenance"]}),
        "no-provenance": json.dumps({"id": "x"}),
    }.items():
        folder = tmp_path / name
        for pack, manifest in (("a-whole-one", json.dumps(whole)), ("broken", text)):
            (folder / pack).mkdir(parents=True)
            (folder / pack / "deck.json").write_text(manifest, encoding="utf-8")
        problems = archive_guard.inspect(archive, bundle_id=BUNDLE_ID, development_decks=folder).failures
        expect(len(problems) == 1, f"{name}: got {problems}")
        broken = folder / "broken" / "deck.json"
        expect(problems[0].startswith(f"archive-guard: cannot read the development pack {broken}"), f"got {problems}")


def test_an_armed_guard_fails_an_archive_with_no_real_deck(tmp_path: Path) -> None:
    """Once armed (#25), a Release with zero real decks fails, as the owner ruled."""
    archive = make_archive(tmp_path)
    problems = archive_guard.inspect(archive, bundle_id=BUNDLE_ID, require_real_deck=True).failures
    expect(problems == [NO_REAL_DECK], f"got {problems}")
    (watch_of(archive) / "Decks").mkdir()
    (watch_of(archive) / "Decks" / "base-text.json").write_text("{}", encoding="utf-8")
    problems = archive_guard.inspect(archive, bundle_id=BUNDLE_ID, require_real_deck=True).failures
    expect(problems == [NO_REAL_DECK], f"base text alone is not a deck: got {problems}")


def test_an_armed_guard_passes_an_archive_with_a_real_deck(tmp_path: Path) -> None:
    """A pack under Decks/ is a real deck."""
    archive = make_archive(tmp_path)
    add_pack(watch_of(archive), "Decks", "waite-smith-1909")
    problems = archive_guard.inspect(archive, bundle_id=BUNDLE_ID, require_real_deck=True).failures
    expect(problems == [], f"got {problems}")


def test_an_armed_guard_fails_a_release_with_both_problems_and_names_both(tmp_path: Path) -> None:
    """No real deck and the development pack are two failures, reported together."""
    archive = make_archive(tmp_path)
    add_pack(watch_of(archive), "DevelopmentDecks", "development")
    problems = archive_guard.inspect(archive, bundle_id=BUNDLE_ID, require_real_deck=True).failures
    expect(problems == [DEVELOPMENT_PACK, NO_REAL_DECK], f"got {problems}")


def test_the_real_deck_check_is_not_armed_until_25(tmp_path: Path) -> None:
    """Until the first real pack exists, the default is unarmed (docs/adr/0016 option a)."""
    expect(archive_guard.REAL_DECK_REQUIRED is False, "armed: update this test and the ADR together")
    expect(failures(make_archive(tmp_path)) == [], "an archive with no deck passes while unarmed")


def test_real_packs_in_the_repository_demand_the_armed_check(tmp_path: Path) -> None:
    """The tripwire: once Decks/ holds a pack, the guard refuses to run unarmed, so #25 cannot forget."""
    decks = tmp_path / "Decks"
    expect(archive_guard.arming_problem(decks, armed=False) is None, "no Decks/ directory: nothing to arm")
    (decks / "waite-smith-1909").mkdir(parents=True)
    (decks / "base-text.json").write_text("{}", encoding="utf-8")
    expect(archive_guard.arming_problem(decks, armed=False) is None, "a directory without deck.json is no pack")
    (decks / "waite-smith-1909" / "deck.json").write_text("{}", encoding="utf-8")
    problem = archive_guard.arming_problem(decks, armed=False)
    expect(
        problem == "archive-guard: Decks/ holds real deck packs (['waite-smith-1909']) but the real-deck check "
        "is not armed; set REAL_DECK_REQUIRED = True in scripts/ci/archive_guard.py (docs/adr/0016)",
        f"got {problem!r}",
    )
    expect(archive_guard.arming_problem(decks, armed=True) is None, "armed: nothing to report")


def test_the_repository_today_needs_no_arming() -> None:
    """The committed tree is consistent: no real pack yet, so the unarmed default is allowed."""
    problem = archive_guard.arming_problem(ROOT / "Decks", armed=archive_guard.REAL_DECK_REQUIRED)
    expect(problem is None, f"{problem}")


def test_the_script_arms_the_real_deck_check_on_request(tmp_path: Path) -> None:
    """``--require-real-deck`` arms the check from the command line, as the archive mode's proof does."""
    archive = make_archive(tmp_path)
    result = run_script("--inspect", str(archive), "--bundle-id", BUNDLE_ID, "--require-real-deck")
    expect(result.returncode == 1, f"exit {result.returncode}: {result.stdout}")
    expect(NO_REAL_DECK in result.stderr, f"stderr: {result.stderr!r}")


def test_the_script_refuses_to_run_unarmed_once_real_packs_exist(tmp_path: Path) -> None:
    """main() applies the tripwire before inspecting anything."""
    decks = tmp_path / "repo" / "Decks"
    (decks / "waite-smith-1909").mkdir(parents=True)
    (decks / "waite-smith-1909" / "deck.json").write_text("{}", encoding="utf-8")
    code = archive_guard.main([str(make_archive(tmp_path)), "--bundle-id", BUNDLE_ID], repo_decks=decks)
    expect(code == 1, f"exit {code}")


# --- StoreKit's test products (docs/adr/0036) -----------------------------------------------


def test_a_storekit_file_anywhere_in_the_archive_fails(tmp_path: Path) -> None:
    """The products of the test store are for tests alone, so no part of an archive may hold them."""
    app = f"Products/Applications/ChronoTarot.app/Watch/{WATCH_APP}"
    for number, path in enumerate(
        (
            f"{app}/Products.storekit",
            f"{app}/PlugIns/{WIDGETS_APPEX}/Products.storekit",
            f"{app}/Resources/PRODUCTS.STOREKIT",
            "Products/Applications/StoreTestHost.app/Products.storekit",
        ),
    ):
        archive = make_archive(tmp_path / str(number))
        (archive / path).parent.mkdir(parents=True, exist_ok=True)
        (archive / path).write_text("{}", encoding="utf-8")
        problems = failures(archive)
        expect(
            problems
            == [
                (
                    f"archive-guard: the archive holds StoreKit test products ({[path]}); "
                    "they are for the StoreKit tests alone (docs/adr/0036)"
                )
            ],
            f"{path}: got {problems}",
        )


# --- The size budget (NFR-4, S7) ------------------------------------------------------------


def test_the_budget_is_60_decimal_megabytes() -> None:
    """60 MB, in the decimal megabytes App Store Connect's limit is stated in."""
    expect(archive_guard.BUDGET_BYTES == SIXTY_MB, f"budget {archive_guard.BUDGET_BYTES}")


def test_a_watch_app_exactly_at_the_budget_passes(tmp_path: Path) -> None:
    """At exactly 60,000,000 bytes the app is within budget."""
    archive = make_archive(tmp_path, watch_bytes=archive_guard.BUDGET_BYTES)
    report = archive_guard.inspect(archive, bundle_id=BUNDLE_ID, budget=archive_guard.BUDGET_BYTES)
    expect(report.failures == [], f"got {report.failures}")
    expect(report.watch_bytes == archive_guard.BUDGET_BYTES, f"measured {report.watch_bytes}")


def test_a_watch_app_one_byte_over_the_budget_fails(tmp_path: Path) -> None:
    """One byte over the budget fails, naming the size and the budget."""
    archive = make_archive(tmp_path, watch_bytes=archive_guard.BUDGET_BYTES + 1)
    problems = failures(archive)
    expect(
        problems
        == [
            (
                "archive-guard: the watch app is 60.00 MB (60,000,001 bytes), over the 60 MB budget "
                "(60,000,000 bytes, NFR-4)"
            )
        ],
        f"got {problems}",
    )


def test_the_script_fails_over_the_budget(tmp_path: Path) -> None:
    """The script exits non-zero over budget."""
    archive = make_archive(tmp_path, watch_bytes=archive_guard.BUDGET_BYTES + 1)
    result = run_script("--inspect", str(archive), "--bundle-id", BUNDLE_ID)
    expect(result.returncode == 1, f"exit {result.returncode}")
    expect("over the 60 MB budget" in result.stderr, f"stderr: {result.stderr!r}")


def test_size_is_apparent_bytes_not_blocks(tmp_path: Path) -> None:
    """A sparse file counts at its full length, and a small file at its length, not its block."""
    (tmp_path / "sparse").touch()
    with (tmp_path / "sparse").open("r+b") as stream:
        stream.truncate(SPARSE_BYTES)
    (tmp_path / "small").write_bytes(b"x")
    expect(archive_guard.apparent_size(tmp_path) == SPARSE_BYTES + 1, f"got {archive_guard.apparent_size(tmp_path)}")


# --- The script's own interface ------------------------------------------------------------


def test_the_script_rejects_unknown_arguments() -> None:
    """A typo is a usage error, not an archive run."""
    result = run_script("--inspekt")
    expect(result.returncode == USAGE_ERROR, f"exit {result.returncode}: {result.stderr}")


def test_the_help_is_the_usage_block() -> None:
    """--help prints exactly the header's usage lines, so an edit to the header cannot cut them off."""
    result = run_script("--help")
    lines = result.stdout.splitlines()
    expect(result.returncode == 0, f"exit {result.returncode}: {result.stderr}")
    expect(len(lines) == USAGE_LINES and lines[0] == "Usage:", f"stdout: {result.stdout!r}")
    expect("scripts/archive-guard.sh " in lines[1] and "--inspect ARCHIVE" in lines[2], f"stdout: {result.stdout!r}")


def test_a_missing_archive_fails(tmp_path: Path) -> None:
    """Inspecting a path with no archive fails."""
    result = run_script("--inspect", str(tmp_path / "none.xcarchive"), "--bundle-id", BUNDLE_ID)
    expect(result.returncode == 1, f"exit {result.returncode}")
    expect("archive-guard: no archive at" in result.stderr, f"stderr: {result.stderr!r}")


def test_the_module_runs_as_a_script(tmp_path: Path) -> None:
    """The Python half runs on its own, as the shell script calls it."""
    module = ROOT / "scripts" / "ci" / "archive_guard.py"
    archive = make_archive(tmp_path)
    result = subprocess.run(
        [sys.executable, str(module), str(archive), "--bundle-id", BUNDLE_ID],
        capture_output=True,
        text=True,
        check=False,
        timeout=60,
    )
    expect(result.returncode == 0, f"exit {result.returncode}: {result.stderr}")


# --- Archive mode, against a fake xcodebuild ---------------------------------------------------

# Answers `-version`, logs every call, and for `archive` copies the fixture
# archive named by FAKE_ARCHIVE to -archivePath, or fails when that is empty.
FAKE_XCODEBUILD = """#!/usr/bin/env python3
import json, os, shutil, sys
args = sys.argv[1:]
with open(os.environ["FAKE_LOG"], "a", encoding="utf-8") as log:
    log.write(json.dumps(args) + "\\n")
if args[:1] == ["-version"]:
    print("Xcode 27.2")
    sys.exit(0)
if args[:1] == ["archive"]:
    if not os.environ["FAKE_ARCHIVE"]:
        print("error: the build failed")
        sys.exit(65)
    shutil.copytree(os.environ["FAKE_ARCHIVE"], args[args.index("-archivePath") + 1])
    sys.exit(0)
sys.exit(64)
"""
FAKE_UNAME = "#!/bin/sh\necho Darwin\n"
EXECUTABLE = 0o755


def run_archive_mode(
    tmp_path: Path,
    fixture: Path | None,
    *,
    out: Path | None = None,
    temp_root: Path | None = None,
) -> tuple[subprocess.CompletedProcess[str], list[list[str]]]:
    """Run scripts/archive-guard.sh with no arguments, with fakes first on the PATH.

    ``out`` is ARCHIVE_GUARD_OUT (default: a directory under ``tmp_path``), and
    ``temp_root`` replaces TMPDIR, so a case can stand for a directory outside
    every place the script may write without pointing it at a real one.
    """
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    for name, text in (("xcodebuild", FAKE_XCODEBUILD), ("uname", FAKE_UNAME)):
        (bin_dir / name).write_text(text, encoding="utf-8")
        (bin_dir / name).chmod(EXECUTABLE)
    log = tmp_path / "xcodebuild.log"
    log.touch()
    env = {
        **os.environ,
        "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
        "FAKE_LOG": str(log),
        "FAKE_ARCHIVE": str(fixture) if fixture is not None else "",
        "ARCHIVE_GUARD_OUT": str(out if out is not None else tmp_path / "out"),
    }
    if temp_root is not None:
        env["TMPDIR"] = str(temp_root)
    result = subprocess.run([str(SCRIPT)], capture_output=True, text=True, check=False, timeout=60, env=env)
    calls = [json.loads(line) for line in log.read_text(encoding="utf-8").splitlines()]
    return result, calls


def test_archive_mode_archives_the_container_unsigned(tmp_path: Path) -> None:
    """The archive is of the ChronoTarot scheme, for a generic iOS device, with signing off, and it passes."""
    fixture = make_archive(tmp_path / "fixture", bundle_id=archive_guard.configured_bundle_id())
    result, calls = run_archive_mode(tmp_path, fixture)
    expect(result.returncode == 0, f"exit {result.returncode}: {result.stdout}{result.stderr}")
    archives = [" ".join(call) for call in calls if call[:1] == ["archive"]]
    expect(len(archives) == 1, f"calls: {calls}")
    for needle in (
        "-scheme ChronoTarot ",
        "-destination generic/platform=iOS",
        "CODE_SIGNING_ALLOWED=NO",
    ):
        expect(needle in archives[0], f"{needle!r} not in {archives[0]!r}")
    # The scheme's Archive action chooses the configuration, as it does for an
    # Organizer archive, so the guard checks what would ship (#100).
    # scripts/xcodeproj/check.py pins that action to Release.
    expect("-configuration" not in archives[0], f"the configuration should be the scheme's: {archives[0]!r}")


def test_archive_mode_proves_the_guard_on_the_real_archive(tmp_path: Path) -> None:
    """After passing, the guard shows each check fails on a copy of the archive made to break it."""
    fixture = make_archive(tmp_path / "fixture", bundle_id=archive_guard.configured_bundle_id())
    result, _ = run_archive_mode(tmp_path, fixture)
    expect(result.returncode == 0, f"exit {result.returncode}: {result.stdout}{result.stderr}")
    expect(NOT_EMBEDDED in result.stdout, f"stdout: {result.stdout!r}")
    expect(MISSING_CONTAINER in result.stdout, f"stdout: {result.stdout!r}")
    expect(DEVELOPMENT_PACK in result.stdout, f"stdout: {result.stdout!r}")
    expect(NO_REAL_DECK in result.stdout, f"stdout: {result.stdout!r}")
    expect(DEVELOPMENT_IN_DECKS.format(packs="['development']") in result.stdout, f"stdout: {result.stdout!r}")
    expect(DEVELOPMENT_IN_DECKS.format(packs="['premium-test']") in result.stdout, f"stdout: {result.stdout!r}")
    for hook in UI_TEST_HOOKS:
        expect(f"Debug-only UI-test hook {hook}" in result.stdout, f"no {hook}: {result.stdout!r}")
    expect(f"names the Debug-only {FAKE_ENTITLEMENTS}" in result.stdout, f"stdout: {result.stdout!r}")
    for bundle in ("watch app", "widget extension"):
        expect(f"the {bundle} holds no {PRIVACY_MANIFEST}" in result.stdout, f"no {bundle}: {result.stdout!r}")


def test_archive_mode_fails_when_xcodebuild_fails(tmp_path: Path) -> None:
    """A failed archive fails the guard, with the reason."""
    result, _ = run_archive_mode(tmp_path, None)
    expect(result.returncode == 1, f"exit {result.returncode}")
    expect("archive-guard: the archive failed" in result.stderr, f"stderr: {result.stderr!r}")


def test_archive_mode_fails_on_an_archive_without_the_watch_app(tmp_path: Path) -> None:
    """An archive whose container lost the watch app fails the guard."""
    fixture = make_archive(tmp_path / "fixture", bundle_id=archive_guard.configured_bundle_id())
    watch_of(fixture).rename(tmp_path / WATCH_APP)
    result, _ = run_archive_mode(tmp_path, fixture)
    expect(result.returncode == 1, f"exit {result.returncode}")
    expect(f"{NOT_EMBEDDED}\n" in result.stderr, f"stderr: {result.stderr!r}")


def test_archive_mode_refuses_an_output_directory_outside_build_and_tmp(tmp_path: Path) -> None:
    """ARCHIVE_GUARD_OUT outside .build/ and TMPDIR is refused, and nothing in it is touched.

    The script clears its output directory, so ARCHIVE_GUARD_OUT=. or $HOME
    must not reach that. Here TMPDIR is a scratch directory, and the output
    directory is a sibling of it standing in for $HOME, holding a file that
    must survive.
    """
    temp_root = tmp_path / "tmp"
    temp_root.mkdir()
    precious = tmp_path / "home"
    precious.mkdir()
    (precious / "keep.txt").write_text("user data", encoding="utf-8")
    fixture = make_archive(temp_root / "fixture", bundle_id=archive_guard.configured_bundle_id())
    result, calls = run_archive_mode(temp_root, fixture, out=precious, temp_root=temp_root)
    expect(result.returncode == USAGE_ERROR, f"exit {result.returncode}: {result.stdout}{result.stderr}")
    expect("archive-guard: ARCHIVE_GUARD_OUT" in result.stderr, f"stderr: {result.stderr!r}")
    expect((precious / "keep.txt").is_file(), "the file in the refused directory was deleted")
    expect(not any(call[:1] == ["archive"] for call in calls), f"it archived anyway: {calls}")


def test_archive_mode_refuses_the_temp_directory_itself(tmp_path: Path) -> None:
    """ARCHIVE_GUARD_OUT must be below TMPDIR, not TMPDIR itself."""
    temp_root = tmp_path / "tmp"
    temp_root.mkdir()
    (temp_root / "keep.txt").write_text("someone else's file", encoding="utf-8")
    result, _ = run_archive_mode(temp_root, None, out=temp_root, temp_root=temp_root)
    expect(result.returncode == USAGE_ERROR, f"exit {result.returncode}: {result.stdout}{result.stderr}")
    expect((temp_root / "keep.txt").is_file(), "the file in TMPDIR was deleted")


# --- The UI-test hook (QE-8) -----------------------------------------------------------


def test_a_watch_binary_holding_the_ui_test_hook_fails(tmp_path: Path) -> None:
    """A Release whose binary still contains the Debug-only hook would let a launch argument break the deck."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        stream.write(b"\0" + UI_TEST_HOOK.encode() + b"\0")
    problems = failures(archive)
    expect(len(problems) == 1, f"got {problems}")
    expect(UI_TEST_HOOK in problems[0] and "ChronoTarot Watch App" in problems[0], f"got {problems}")


def test_a_watch_binary_holding_the_hold_reveal_hook_fails(tmp_path: Path) -> None:
    """A Release that still held the reveal-holding hook would let a launch argument stall every reveal."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        stream.write(b"\0" + HOLD_REVEAL_HOOK.encode() + b"\0")
    problems = failures(archive)
    expect(len(problems) == 1, f"got {problems}")
    expect(HOLD_REVEAL_HOOK in problems[0] and "ChronoTarot Watch App" in problems[0], f"got {problems}")


def test_a_watch_binary_holding_the_in_memory_journal_hook_fails(tmp_path: Path) -> None:
    """A Release that still held the in-memory journal hook would let a launch argument lose every draw."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        stream.write(b"\0" + IN_MEMORY_JOURNAL_HOOK.encode() + b"\0")
    problems = failures(archive)
    expect(len(problems) == 1, f"got {problems}")
    expect(IN_MEMORY_JOURNAL_HOOK in problems[0] and "ChronoTarot Watch App" in problems[0], f"got {problems}")


def test_a_watch_binary_holding_the_reversed_journal_hook_fails(tmp_path: Path) -> None:
    """A Release that still held the reversed-entry hook would let a launch argument replace the journal."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        stream.write(b"\0" + REVERSED_JOURNAL_HOOK.encode() + b"\0")
    problems = failures(archive)
    expect(len(problems) == 1, f"got {problems}")
    expect(REVERSED_JOURNAL_HOOK in problems[0] and "ChronoTarot Watch App" in problems[0], f"got {problems}")


def test_a_watch_binary_holding_the_reduce_motion_hook_fails(tmp_path: Path) -> None:
    """A Release that still held the reduce-motion hook would let a launch argument override the wearer's setting."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        stream.write(b"\0" + REDUCE_MOTION_HOOK.encode() + b"\0")
    problems = failures(archive)
    expect(len(problems) == 1, f"got {problems}")
    expect(REDUCE_MOTION_HOOK in problems[0] and "ChronoTarot Watch App" in problems[0], f"got {problems}")


def test_a_watch_binary_holding_the_open_on_hook_fails(tmp_path: Path) -> None:
    """A Release that still held the open-on hook would let a launch argument choose the page the app opens on."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        stream.write(b"\0" + OPEN_ON_HOOK.encode() + b"\0")
    problems = failures(archive)
    expect(len(problems) == 1, f"got {problems}")
    expect(OPEN_ON_HOOK in problems[0] and "ChronoTarot Watch App" in problems[0], f"got {problems}")


def test_each_hook_in_the_watch_app_is_reported(tmp_path: Path) -> None:
    """Every hook leaking gives one failure each, so none hides behind another."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        for hook in UI_TEST_HOOKS:
            stream.write(b"\0" + hook.encode() + b"\0")
    problems = failures(archive)
    expect(len(problems) == len(archive_guard.UI_TEST_HOOKS), f"got {problems}")
    expect(UI_TEST_HOOK in problems[0] and HOLD_REVEAL_HOOK in problems[1], f"got {problems}")
    expect(IN_MEMORY_JOURNAL_HOOK in problems[2] and REVERSED_JOURNAL_HOOK in problems[3], f"got {problems}")
    expect(REDUCE_MOTION_HOOK in problems[4] and OPEN_ON_HOOK in problems[5], f"got {problems}")
    expect(OWN_PREMIUM_HOOK in problems[6] and STOREKIT_HOOK in problems[7], f"got {problems}")


def test_a_watch_binary_holding_the_owned_deck_hook_fails(tmp_path: Path) -> None:
    """A Release that still held the owned-deck hook would let a launch argument unlock a deck (IAP-11)."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        stream.write(b"\0" + OWN_PREMIUM_HOOK.encode() + b"\0")
    problems = failures(archive)
    expect(len(problems) == 1, f"got {problems}")
    expect(OWN_PREMIUM_HOOK in problems[0] and "ChronoTarot Watch App" in problems[0], f"got {problems}")


def test_a_watch_binary_holding_the_storekit_hook_fails(tmp_path: Path) -> None:
    """A Release that still held the StoreKit hook would hold the switch that chooses the fake store (IAP-11)."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        stream.write(b"\0" + STOREKIT_HOOK.encode() + b"\0")
    problems = failures(archive)
    expect(len(problems) == 1, f"got {problems}")
    expect(STOREKIT_HOOK in problems[0] and "ChronoTarot Watch App" in problems[0], f"got {problems}")


def test_a_watch_binary_naming_the_fake_entitlements_fails(tmp_path: Path) -> None:
    """A Release that compiled the fake in could own a deck nobody bought (docs/adr/0030)."""
    archive = make_archive(tmp_path)
    binary = watch_of(archive) / "ChronoTarot Watch App"
    with binary.open("ab") as stream:
        # As Swift mangles a type's name: its length, then the name.
        stream.write(b"$s9DeckStore23" + FAKE_ENTITLEMENTS.encode() + b"C\0")
    problems = failures(archive)
    expect(len(problems) == 1, f"got {problems}")
    expect(FAKE_ENTITLEMENTS in problems[0] and "ChronoTarot Watch App" in problems[0], f"got {problems}")


def test_the_guard_searches_for_the_fake_the_package_defines() -> None:
    """The guard's text is the Swift type's name, and its whole file is compiled only in Debug."""
    expect(archive_guard.FAKE_ENTITLEMENTS == FAKE_ENTITLEMENTS, "the guard searches for another name")
    source = archive_guard.FAKE_ENTITLEMENTS_SOURCE.read_text(encoding="utf-8")
    expect(f"public actor {FAKE_ENTITLEMENTS}:" in source, "the fake has another name")
    code = [line for line in source.splitlines() if line.strip()]
    expect(code[0] == "#if DEBUG" and code[-1] == "#endif", "the fake's whole file must be inside #if DEBUG")


def test_the_hook_is_found_in_any_file_of_the_watch_app(tmp_path: Path) -> None:
    """A framework or resource that carries it fails as the main binary would."""
    archive = make_archive(tmp_path)
    framework = watch_of(archive) / "Frameworks" / "AppShell.framework"
    framework.mkdir(parents=True)
    (framework / "AppShell").write_bytes(UI_TEST_HOOK.encode())
    problems = failures(archive)
    expect(problems and "Frameworks/AppShell.framework/AppShell" in problems[0], f"got {problems}")


def test_the_hook_is_found_across_a_chunk_boundary(tmp_path: Path) -> None:
    """The file is read in chunks; text that straddles two chunks must still be found."""
    path = tmp_path / "binary"
    needle = UI_TEST_HOOK.encode()
    path.write_bytes(b"x" * (archive_guard.SCAN_CHUNK - 5) + needle)
    expect(archive_guard.files_containing(tmp_path, needle) == ["binary"], "a straddling match was missed")


def test_a_watch_app_without_the_hook_passes_the_hook_check(tmp_path: Path) -> None:
    """The well-formed archive has no hook text, so the check adds no failure."""
    expect(archive_guard.check_ui_test_hook(watch_of(make_archive(tmp_path))) == [], "a clean app failed")


def test_the_guard_searches_for_the_argument_the_app_defines() -> None:
    """The guard's text and the Swift hook's argument are the same, and the hook is compiled only in Debug."""
    expect(archive_guard.UI_TEST_HOOKS == UI_TEST_HOOKS, "the guard searches for other arguments")
    source = archive_guard.HOOK_SOURCE.read_text(encoding="utf-8")
    for hook in archive_guard.UI_TEST_HOOKS:
        expect(f'"{hook}"' in source, f"{archive_guard.HOOK_SOURCE} no longer defines {hook}")
    code = [line for line in source.splitlines() if line.strip()]
    expect(code[0] == "#if DEBUG" and code[-1] == "#endif", "the hook's whole file must be inside #if DEBUG")


def test_the_hooks_debug_only_helpers_are_compiled_only_in_debug() -> None:
    """The types only the hooks use are compiled out of Release with them, so none of their code ships."""
    for name in (
        "PrefilledJournalStore.swift",
        "FailFirstReadDeckSource.swift",
        "HeldClock.swift",
        "ReduceMotionLaunch.swift",
    ):
        path = archive_guard.HOOK_SOURCE.parent / name
        code = [line for line in path.read_text(encoding="utf-8").splitlines() if line.strip()]
        expect(code[0] == "#if DEBUG" and code[-1] == "#endif", f"{path.name}'s whole file must be inside #if DEBUG")


def test_the_draw_stages_reduce_motion_probe_is_compiled_only_in_debug() -> None:
    """The probe a UI test reads sits beside the draw stage (#195), and none of its code ships in Release."""
    sources = ROOT / "Packages" / "ChronoTarotKit" / "Sources" / "DesignSystem" / "Glass"
    for name in ("ReduceMotionProbe.swift", "ReduceMotionProbing.swift"):
        code = [line for line in (sources / name).read_text(encoding="utf-8").splitlines() if line.strip()]
        expect(code[0] == "#if DEBUG" and code[-1] == "#endif", f"{name}'s whole file must be inside #if DEBUG")
    stage = [line.strip() for line in (sources / "DrawStage.swift").read_text(encoding="utf-8").splitlines()]
    probing = [index for index, line in enumerate(stage) if "ReduceMotionProbing(" in line]
    expect(len(probing) == 1, f"the draw stage lays the probe {len(probing)} times")
    expect(
        stage[probing[0] - 1] == "#if DEBUG" and stage[probing[0] + 1] == "#endif",
        "the draw stage lays the probe in Debug only",
    )


# --- The widget extension and networking (docs/adr/0028, #50) ------------------------------------


def test_a_well_formed_archive_embeds_the_widget_extension(tmp_path: Path) -> None:
    """The fixture holds the widget extension, and the guard finds nothing wrong with it."""
    archive = make_archive(tmp_path)
    expect(archive_guard.check_widget_extension(watch_of(archive), BUNDLE_ID) == [], "a good extension failed")
    expect(failures(archive) == [], f"got {failures(archive)}")


def test_a_watch_app_without_the_widget_extension_fails(tmp_path: Path) -> None:
    """Taking the extension out of PlugIns/ fails the guard with its own message."""
    archive = make_archive(tmp_path)
    shutil.rmtree(widgets_of(archive))
    expect(failures(archive) == [NO_WIDGETS], f"got {failures(archive)}")


def test_a_watch_app_without_plugins_fails(tmp_path: Path) -> None:
    """A watch app with no PlugIns/ directory at all fails the same way."""
    archive = make_archive(tmp_path)
    plugins = watch_of(archive) / "PlugIns"
    plugins.rename(tmp_path / "PlugIns")
    expect(failures(archive) == [NO_WIDGETS], f"got {failures(archive)}")


def test_a_second_extension_fails(tmp_path: Path) -> None:
    """The watch app embeds the widget extension and nothing else."""
    archive = make_archive(tmp_path)
    write_plist(watch_of(archive) / "PlugIns" / "Extra.appex" / "Info.plist", {"CFBundleIdentifier": "x"})
    expected = (
        f"archive-guard: the watch app's PlugIns/ holds 2 extensions, expected one: ['{WIDGETS_APPEX}', 'Extra.appex']"
    )
    expect(failures(archive) == [expected], f"got {failures(archive)}")


def test_an_extension_with_another_bundle_id_fails(tmp_path: Path) -> None:
    """The extension's identifier is the watch app's with .widgets after it."""
    archive = make_archive(tmp_path)
    edit_plist(widgets_of(archive) / "Info.plist", CFBundleIdentifier="com.example.other")
    expected = (
        f"archive-guard: the widget extension has CFBundleIdentifier 'com.example.other', expected '{WIDGETS_ID}'"
    )
    expect(failures(archive) == [expected], f"got {failures(archive)}")


def test_an_extension_that_is_not_a_widget_fails(tmp_path: Path) -> None:
    """An extension whose Info.plist names another extension point is not the widget."""
    archive = make_archive(tmp_path)
    edit_plist(widgets_of(archive) / "Info.plist", NSExtension={"NSExtensionPointIdentifier": "com.apple.watchkit"})
    expected = (
        "archive-guard: the widget extension's NSExtensionPointIdentifier is 'com.apple.watchkit', "
        f"expected '{WIDGET_EXTENSION_POINT}'"
    )
    expect(failures(archive) == [expected], f"got {failures(archive)}")


def test_an_extension_without_an_extension_point_fails(tmp_path: Path) -> None:
    """An Info.plist with no NSExtension names no extension point."""
    archive = make_archive(tmp_path)
    edit_plist(widgets_of(archive) / "Info.plist", NSExtension=None)
    expected = (
        f"archive-guard: the widget extension's NSExtensionPointIdentifier is None, expected '{WIDGET_EXTENSION_POINT}'"
    )
    expect(failures(archive) == [expected], f"got {failures(archive)}")


def test_the_guard_looks_for_each_networking_name() -> None:
    """The guard's list of networking names is the one written out here."""
    expect(archive_guard.NETWORKING_MARKERS == NETWORKING, f"got {archive_guard.NETWORKING_MARKERS}")


def test_a_widget_binary_that_names_networking_fails(tmp_path: Path) -> None:
    """Each networking name in the widget extension's binary is its own failure."""
    for marker in NETWORKING:
        archive = make_archive(tmp_path / marker)
        (widgets_of(archive) / "ChronoTarot Widgets").write_bytes(b"\0_OBJC_CLASS_$_" + marker.encode() + b"\0")
        expected = (
            f"archive-guard: the watch app names {marker} in ['PlugIns/{WIDGETS_APPEX}/ChronoTarot Widgets']; "
            "the app makes no network requests of its own (non-negotiable 2)"
        )
        expect(failures(archive) == [expected], f"{marker}: got {failures(archive)}")


def test_a_watch_binary_that_names_networking_fails(tmp_path: Path) -> None:
    """The watch app's own binary is checked as the extension's is."""
    archive = make_archive(tmp_path)
    (watch_of(archive) / "Frameworks.bin").write_bytes(b"/System/Library/Frameworks/Network.framework/Network")
    got = failures(archive)
    expect(len(got) == 1 and "names Network.framework in ['Frameworks.bin']" in got[0], f"got {got}")


# --- The privacy manifests (NFR-6, #57) ----------------------------------------------------------


def no_manifest(bundle: str) -> str:
    """The failure for a bundle without a privacy manifest."""
    return f"archive-guard: the {bundle} holds no {PRIVACY_MANIFEST}; each bundle needs its own (NFR-6)"


def test_each_bundle_without_a_privacy_manifest_fails(tmp_path: Path) -> None:
    """The watch app and the widget extension each need a manifest: one does not stand for the other."""
    archive = make_archive(tmp_path)
    (watch_of(archive) / PRIVACY_MANIFEST).unlink()
    expect(failures(archive) == [no_manifest("watch app")], f"got {failures(archive)}")
    (widgets_of(archive) / PRIVACY_MANIFEST).unlink()
    both = [no_manifest("watch app"), no_manifest("widget extension")]
    expect(failures(archive) == both, f"got {failures(archive)}")


def test_a_privacy_manifest_that_says_anything_else_fails(tmp_path: Path) -> None:
    """Tracking, a tracking domain, collected data, or another set of reasons fails, naming the key."""
    changes: dict[str, object] = {
        "NSPrivacyTracking": True,
        "NSPrivacyTrackingDomains": ["example.com"],
        "NSPrivacyCollectedDataTypes": [{"NSPrivacyCollectedDataType": "NSPrivacyCollectedDataTypeUserID"}],
        "NSPrivacyAccessedAPITypes": [{**USER_DEFAULTS_USE, "NSPrivacyAccessedAPITypeReasons": ["CA92.1"]}],
    }
    for key, value in changes.items():
        archive = make_archive(tmp_path / key)
        for bundle, directory in (("watch app", watch_of(archive)), ("widget extension", widgets_of(archive))):
            edit_plist(directory / PRIVACY_MANIFEST, **{key: value})
            got = failures(archive)
            expect(len(got) == 1, f"{bundle}, {key}: got {got}")
            expect(got[0].startswith(f"archive-guard: the {bundle}'s {PRIVACY_MANIFEST} has {key} "), f"got {got}")
            write_plist(directory / PRIVACY_MANIFEST, WATCH_PRIVACY if bundle == "watch app" else WIDGETS_PRIVACY)


def test_a_privacy_manifest_missing_a_key_or_holding_another_fails(tmp_path: Path) -> None:
    """A key left out is not the same as its empty value, and an unknown key says something unchecked."""
    archive = make_archive(tmp_path)
    edit_plist(watch_of(archive) / PRIVACY_MANIFEST, NSPrivacyTracking=None)
    edit_plist(widgets_of(archive) / PRIVACY_MANIFEST, NSPrivacyOther=True)
    expected = [
        f"archive-guard: the watch app's {PRIVACY_MANIFEST} has NSPrivacyTracking None, expected False (NFR-6)",
        f"archive-guard: the widget extension's {PRIVACY_MANIFEST} has NSPrivacyOther True, expected None (NFR-6)",
    ]
    expect(failures(archive) == expected, f"got {failures(archive)}")


def test_a_privacy_manifest_that_does_not_parse_fails(tmp_path: Path) -> None:
    """A manifest that is not a property list is reported as unreadable, not as missing."""
    archive = make_archive(tmp_path)
    (watch_of(archive) / PRIVACY_MANIFEST).write_text("not a plist", encoding="utf-8")
    got = failures(archive)
    start = f"archive-guard: cannot read the watch app's {PRIVACY_MANIFEST}: "
    expect(len(got) == 1 and got[0].startswith(start), f"got {got}")


def test_the_source_privacy_manifests_say_what_the_guard_expects() -> None:
    """The source files pass the same check, so the gate finds a wrong one without an archive."""
    for target, label, expected in (
        ("ChronoTarot Watch App", "watch app", archive_guard.WATCH_PRIVACY),
        ("ChronoTarot Widgets", "widget extension", archive_guard.WIDGETS_PRIVACY),
    ):
        got = archive_guard.check_privacy_manifest(ROOT / "App" / target, label, expected)
        expect(got == [], f"{target}: got {got}")
