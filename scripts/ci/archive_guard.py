#!/usr/bin/env python3
"""Inspect an archive of the ChronoTarot container scheme. scripts/archive-guard.sh runs it.

The checks (docs/SPEC.md 12.4, REL-9, REL-10, NFR-4, S7):

* The archive's application is ``Applications/ChronoTarot.app``, the iOS
  container, and it is the watch-only stub Xcode makes for a
  ``watchapp2-container`` target: its Info.plist has ``ITSWatchOnlyContainer``
  and ``LSApplicationLaunchProhibited``, and it carries the app's bundle
  identifier. Its top level holds nothing but what Xcode puts in that stub:
  Info.plist, PkgInfo, the executable Info.plist names, the stub's compiled
  asset catalog, ``Watch/``, and a signature once signed. So no framework,
  plug-in, resource or second executable can be added to it. That the
  executable is the stub Xcode copies from the SDK, and not compiled code, is
  checked on the project: scripts/xcodeproj/check.py fails if the container
  target has any sources.
* ``ChronoTarot.app/Watch/`` holds exactly one app, and it is ChronoTarot's
  watch app: bundle identifier ``<id>.watchkitapp``, ``WKWatchOnly`` true, and
  no ``WKCompanionAppBundleIdentifier``.
* The watch app embeds the widget extension (docs/adr/0028): its
  ``PlugIns/`` holds exactly one app extension, with bundle identifier
  ``<id>.watchkitapp.widgets``, whose Info.plist names the WidgetKit
  extension point. scripts/xcodeproj/check.py checks the same on the project;
  this checks what would ship.
* Nothing in the watch app, its widget extension included, links a
  networking framework or names a networking class (non-negotiable 2,
  NFR-5): no file holds ``Network.framework``, ``WatchConnectivity.framework``,
  ``NSURLSession`` or ``NSURLConnection``. A binary that uses one names it in
  its load commands or its symbol table, so a ``URLSession`` the
  ``no_networking`` lint rule missed would still be caught here. StoreKit
  talks to Apple from its own process and names none of them.
* The watch app and its widget extension each hold a ``PrivacyInfo.xcprivacy``
  that says exactly what ``WATCH_PRIVACY`` and ``WIDGETS_PRIVACY`` do (NFR-6,
  REL-4): no tracking, no tracking domain, no collected data, and only the
  required-reason APIs that bundle's own code calls. Apple asks for one in the
  bundle of each executable, and the package's modules are linked into both
  executables statically, so what a module calls is declared by each bundle
  that links it, and the package needs no manifest of its own. The iOS
  container has no code, so it needs none and may hold none.
* The watch app is at most 60 MB.
* The watch app holds no placeholder content (docs/adr/0016): no
  ``DevelopmentDecks/``, the development packs only Debug builds bundle, and
  no ``deck.json`` anywhere but ``Decks/<pack>/``, where the real packs go.
  Nor is a development pack let in by moving it: a pack in ``Decks/`` whose id
  is that of any pack in the repository's ``DevelopmentDecks/``, such as
  ``development`` or ``premium-test`` (docs/adr/0030), or whose provenance
  shares any field with one's, fails, so the check does not rest on location
  alone. Once armed, it must also hold at least one real pack in ``Decks/``,
  and a development pack does not count as one. The owner
  ruled that a Release with zero real decks fails; until #25 adds the first
  real pack there is none to require, so the check is armed by
  ``REAL_DECK_REQUIRED`` (or ``--require-real-deck``), and a tripwire refuses
  to run unarmed once the repository's ``Decks/`` holds a pack, so #25 cannot
  forget to arm it.
* The watch app holds no UI-test hook (QE-8): no file in it contains the
  text of any Debug-only launch argument: the one that makes the deck
  source fail, the one that holds the reveal, the one that keeps the
  journal in memory, the one that opens it holding a reversed entry, the one
  that turns Reduce Motion on, the one that opens the app on a page other than
  Draw, and the one that makes the wearer own the premium test deck. ``#if
  DEBUG`` compiles the hooks out of Release, and this proves it on what would
  ship. Each argument is longer than 15 bytes, so Swift keeps it as text in
  the binary rather than packing it into a small-string immediate.
* The watch app holds no fake entitlements (IAP-11, docs/adr/0030): no file in
  it names ``FakeEntitlementProvider``, the Debug-only type that says a deck
  is owned. Swift writes every type's name into the binary that defines it, so
  a Release that compiled the fake in would be caught here.
* No file anywhere in the archive is a ``.storekit`` file (docs/adr/0036): the
  products StoreKit's test store sells are a resource of the StoreKit tests,
  and an archive that holds them holds something of those tests.

How size is measured: the sum of the apparent sizes, in bytes, of every file in
the embedded watch app, before app thinning. App Store Connect's watchOS limit
of 75 MB is a "maximum uncompressed app size", checked per watchOS variant after
thinning (error 90389), and thinning only removes content, so this figure is an
upper bound on what App Store Connect measures. The budget is 60 MB in decimal
megabytes, 60,000,000 bytes, the unit Apple's limit is written in.

It needs only the Python standard library and no Xcode, so the tests run it on
fixture archives on Linux as well as on a Mac.

Usage: scripts/ci/archive_guard.py ARCHIVE [--bundle-id ID] [--budget BYTES] [--require-real-deck]
"""

from __future__ import annotations

import argparse
import json
import os
import plistlib
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
IDENTITY_CONFIG = ROOT / "App" / "Config" / "Identity.xcconfig"
# The real deck packs, in the repository and in the watch app alike.
REAL_DECKS = "Decks"
REPO_DECKS = ROOT / REAL_DECKS
# The placeholder packs only Debug builds bundle (docs/adr/0016).
DEVELOPMENT_DECKS = "DevelopmentDecks"
MANIFEST = "deck.json"
# The development packs in the repository. Their ids and provenance mark a copy
# of one however it is moved or renamed.
REPO_DEVELOPMENT_DECKS = ROOT / DEVELOPMENT_DECKS
# The Debug-only launch arguments a UI test uses (QE-8): one makes the app's
# deck source fail its first read, so a UI test can drive the deck-failure
# screen; one holds the reveal until it is skipped; one keeps the journal in
# memory, so a UI test counts only its own draws; one opens that journal
# already holding a reversed entry, so a UI test sees one without a seed; one
# turns Reduce Motion on below the app's root, so a UI test runs the
# cross-fades (UX-2); one opens the app on a page other than Draw, so a UI test
# of a page needs no swipe (#217); one makes the wearer own the premium test
# deck, so a UI test can choose it with no purchase (IAP-11); and one has a
# Debug build buy from StoreKit, for a run by hand (docs/adr/0037).
# Their text must never be in a Release watch app. HOOK_SOURCE defines them; a
# test keeps the two in step.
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
HOOK_SOURCE = ROOT / "Packages" / "ChronoTarotKit" / "Sources" / "AppShell" / "Live" / "DebugLaunchHooks.swift"
# The Debug-only type that says the wearer owns a deck (docs/adr/0030), and
# where it is defined; a test keeps the two in step.
FAKE_ENTITLEMENTS = "FakeEntitlementProvider"
FAKE_ENTITLEMENTS_SOURCE = (
    ROOT / "Packages" / "ChronoTarotKit" / "Sources" / "DeckStore" / "FakeEntitlementProvider.swift"
)
# The extension of StoreKit's test products, in lower case (docs/adr/0036).
STOREKIT_SUFFIX = ".storekit"
# How much of a file is read at a time when searching it for the hook.
SCAN_CHUNK = 1 << 20
# Whether a Release must hold at least one real deck. #25, which adds the first
# real pack, sets it to True; arming_problem() fails the guard if Decks/ holds
# a pack while it is still False (docs/adr/0016).
REAL_DECK_REQUIRED = False

# The widget extension the watch app embeds (docs/adr/0028).
PLUGINS_DIR = "PlugIns"
WIDGETS_SUFFIX = ".watchkitapp.widgets"
WIDGET_EXTENSION_POINT = "com.apple.widgetkit-extension"
# What a file names when its code links or calls into networking. Swift's
# URLSession is the Objective-C class NSURLSession underneath, so its symbol
# names it; NWConnection lives in Network.framework.
NETWORKING_MARKERS = ("Network.framework", "WatchConnectivity.framework", "NSURLSession", "NSURLConnection")

# What each bundle's privacy manifest says (NFR-6). The reasons are Apple's
# (https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes):
# 1C8F.1 is defaults shared in an App Group, where the settings live
# (docs/adr/0024), and CA92.1 is defaults only the app can read, where they
# used to live: the app copies them once, and falls back to them if the App
# Group's cannot be had. The widget extension reads the journal and no defaults.
PRIVACY_MANIFEST = "PrivacyInfo.xcprivacy"
WIDGETS_PRIVACY: dict[str, Any] = {
    "NSPrivacyTracking": False,
    "NSPrivacyTrackingDomains": [],
    "NSPrivacyCollectedDataTypes": [],
    "NSPrivacyAccessedAPITypes": [],
}
WATCH_PRIVACY: dict[str, Any] = {
    **WIDGETS_PRIVACY,
    "NSPrivacyAccessedAPITypes": [
        {
            "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
            "NSPrivacyAccessedAPITypeReasons": ["1C8F.1", "CA92.1"],
        },
    ],
}

CONTAINER = "ChronoTarot.app"
APPLICATION_PATH = f"Applications/{CONTAINER}"
WATCH_DIR = "Watch"
# 60 MB as decimal megabytes: the unit of App Store Connect's 75 MB limit.
MEGABYTE = 1_000_000
BUDGET_MB = 60
BUDGET_BYTES = BUDGET_MB * MEGABYTE
# What a watchapp2-container stub holds at its top level, besides the executable
# its Info.plist names: Xcode's generated Info.plist and PkgInfo, the compiled
# MessagesApplicationStub asset catalog (DarwinProductTypes.xcspec), the
# embedded watch app, and the signature a signed export adds.
STUB_ENTRIES = frozenset({"Info.plist", "PkgInfo", "Assets.car", WATCH_DIR, "_CodeSignature"})
# The keys Xcode adds to a watchapp2-container's Info.plist (DarwinProductTypes.xcspec).
STUB_KEYS = ("ITSWatchOnlyContainer", "LSApplicationLaunchProhibited")

_BUNDLE_ID_SETTING = re.compile(r"^\s*CHRONOTAROT_BUNDLE_ID\s*=\s*(?P<value>\S+)\s*$", re.MULTILINE)


class GuardError(Exception):
    """The archive cannot be inspected any further."""


@dataclass
class Report:
    """What the inspection found."""

    failures: list[str] = field(default_factory=list)
    watch_bytes: int | None = None
    container_entries: list[str] = field(default_factory=list)


def configured_bundle_id(identity: Path = IDENTITY_CONFIG) -> str:
    """The bundle identifier App/Config/Identity.xcconfig sets.

    Raises:
        GuardError: the file does not set it exactly once.
    """
    values = _BUNDLE_ID_SETTING.findall(identity.read_text(encoding="utf-8"))
    if len(values) != 1:
        message = f"archive-guard: {identity} must set CHRONOTAROT_BUNDLE_ID exactly once"
        raise GuardError(message)
    return str(values[0])


def apparent_size(directory: Path) -> int:
    """The sum of the apparent sizes of every file under ``directory``, in bytes.

    Apparent sizes, not allocated blocks: a sparse file counts at its length,
    and a small file at its length rather than a whole block. Symbolic links
    count at their own size and are not followed.
    """
    total = 0
    for parent, directories, files in os.walk(directory):
        for name in files:
            total += Path(parent, name).lstat().st_size
        for name in directories:
            path = Path(parent, name)
            if path.is_symlink():
                total += path.lstat().st_size
    return total


def read_plist(path: Path, label: str) -> dict[str, Any]:
    """Read the property list at ``path``, in the bundle called ``label``, as a dictionary.

    Raises:
        GuardError: it is missing, unreadable, or not a dictionary.
    """
    try:
        with path.open("rb") as stream:
            values = plistlib.load(stream)
    except (OSError, plistlib.InvalidFileException, ValueError) as error:
        message = f"archive-guard: cannot read {label}'s {path.name}: {error}"
        raise GuardError(message) from error
    if not isinstance(values, dict):
        message = f"archive-guard: {label}'s {path.name} is not a dictionary"
        raise GuardError(message)
    return values


def megabytes(size: int) -> str:
    """A byte count in decimal megabytes, with the exact bytes beside it."""
    return f"{size / MEGABYTE:.2f} MB ({size:,} bytes)"


def check_archive_info(archive: Path) -> list[str]:
    """The archive's application is the container."""
    info = read_plist(archive / "Info.plist", "the archive")
    properties = info.get("ApplicationProperties")
    path = properties.get("ApplicationPath") if isinstance(properties, dict) else None
    if path != APPLICATION_PATH:
        return [f"archive-guard: the archive's application is {path!r}, expected {APPLICATION_PATH!r}"]
    return []


def check_container(container: Path, bundle_id: str) -> list[str]:
    """The container is the watch-only stub: its Info.plist keys, the app's identifier, and only the stub's files."""
    info = read_plist(container / "Info.plist", CONTAINER)
    failures: list[str] = []
    if info.get("CFBundleIdentifier") != bundle_id:
        failures.append(
            f"archive-guard: {CONTAINER} has CFBundleIdentifier {info.get('CFBundleIdentifier')!r}, "
            f"expected {bundle_id!r}",
        )
    failures += [
        f"archive-guard: {CONTAINER} is not the watch-only stub: {key} is not true"
        for key in STUB_KEYS
        if info.get(key) is not True
    ]
    executable = info.get("CFBundleExecutable")
    allowed = STUB_ENTRIES | ({executable} if isinstance(executable, str) else set())
    extra = sorted(entry.name for entry in container.iterdir() if entry.name not in allowed)
    if extra:
        failures.append(
            f"archive-guard: {CONTAINER} holds {extra}, which the stub does not; "
            "it may hold only the stub and the watch app (REL-9)",
        )
    return failures


def find_watch_app(container: Path) -> Path:
    """The one app in ``ChronoTarot.app/Watch/``.

    Raises:
        GuardError: there is none, or more than one.
    """
    watch_dir = container / WATCH_DIR
    apps = sorted(path for path in watch_dir.glob("*.app") if path.is_dir()) if watch_dir.is_dir() else []
    if not apps:
        message = f"archive-guard: watch app not embedded in {CONTAINER}/{WATCH_DIR}/"
        raise GuardError(message)
    if len(apps) > 1:
        names = [app.name for app in apps]
        message = f"archive-guard: {CONTAINER}/{WATCH_DIR}/ holds {len(apps)} apps, expected one: {names}"
        raise GuardError(message)
    return apps[0]


def check_privacy_manifest(bundle: Path, label: str, expected: dict[str, Any]) -> list[str]:
    """The bundle holds its own privacy manifest, and it says exactly what ``expected`` does (NFR-6)."""
    path = bundle / PRIVACY_MANIFEST
    if not path.is_file():
        return [f"archive-guard: the {label} holds no {PRIVACY_MANIFEST}; each bundle needs its own (NFR-6)"]
    try:
        manifest = read_plist(path, f"the {label}")
    except GuardError as error:
        return [str(error)]
    return [
        f"archive-guard: the {label}'s {PRIVACY_MANIFEST} has {key} {manifest.get(key)!r}, "
        f"expected {expected.get(key)!r} (NFR-6)"
        for key in sorted(expected.keys() | manifest.keys())
        if key not in manifest or key not in expected or manifest[key] != expected[key]
    ]


def check_watch_app(watch: Path, bundle_id: str) -> list[str]:
    """The embedded app is ChronoTarot's watch app, watch-only, with its privacy manifest."""
    info = read_plist(watch / "Info.plist", "the watch app")
    expected = f"{bundle_id}.watchkitapp"
    failures: list[str] = []
    if info.get("CFBundleIdentifier") != expected:
        failures.append(
            f"archive-guard: the watch app has CFBundleIdentifier {info.get('CFBundleIdentifier')!r}, "
            f"expected {expected!r}",
        )
    if info.get("WKWatchOnly") is not True:
        failures.append("archive-guard: the watch app is not watch-only: WKWatchOnly is not true")
    if "WKCompanionAppBundleIdentifier" in info:
        failures.append("archive-guard: the watch app names a companion (WKCompanionAppBundleIdentifier)")
    return failures + check_privacy_manifest(watch, "watch app", WATCH_PRIVACY)


def check_widget_extension(watch: Path, bundle_id: str) -> list[str]:
    """The watch app embeds one app extension: ChronoTarot's widget extension, with its privacy manifest."""
    plugins = watch / PLUGINS_DIR
    extensions = sorted(path for path in plugins.glob("*.appex") if path.is_dir()) if plugins.is_dir() else []
    if not extensions:
        return [
            f"archive-guard: the widget extension is not embedded in the watch app's {PLUGINS_DIR}/ (docs/adr/0028)"
        ]
    if len(extensions) > 1:
        names = [extension.name for extension in extensions]
        return [
            f"archive-guard: the watch app's {PLUGINS_DIR}/ holds {len(extensions)} extensions, expected one: {names}"
        ]
    info = read_plist(extensions[0] / "Info.plist", "the widget extension")
    expected = f"{bundle_id}{WIDGETS_SUFFIX}"
    failures: list[str] = []
    if info.get("CFBundleIdentifier") != expected:
        failures.append(
            f"archive-guard: the widget extension has CFBundleIdentifier {info.get('CFBundleIdentifier')!r}, "
            f"expected {expected!r}",
        )
    extension = info.get("NSExtension")
    point = extension.get("NSExtensionPointIdentifier") if isinstance(extension, dict) else None
    if point != WIDGET_EXTENSION_POINT:
        failures.append(
            f"archive-guard: the widget extension's NSExtensionPointIdentifier is {point!r}, "
            f"expected {WIDGET_EXTENSION_POINT!r}",
        )
    return failures + check_privacy_manifest(extensions[0], "widget extension", WIDGETS_PRIVACY)


def check_offline(watch: Path) -> list[str]:
    """Nothing in the watch app names a networking framework or class: one failure per marker found."""
    messages: list[str] = []
    for marker in NETWORKING_MARKERS:
        holders = files_containing(watch, marker.encode())
        if holders:
            messages.append(
                f"archive-guard: the watch app names {marker} in {holders}; the app makes no network requests "
                "of its own (non-negotiable 2)"
            )
    return messages


def packs_in(decks: Path) -> list[str]:
    """The names of the packs directly under ``decks``: directories holding a deck.json."""
    return sorted(manifest.parent.name for manifest in decks.glob(f"*/{MANIFEST}"))


def read_manifest(path: Path) -> dict[str, Any] | None:
    """A deck.json as a dictionary, or None when it is not a JSON object.

    The deck tool validates a manifest's contents; here a manifest is only read
    for what identifies a development pack, so one that does not parse is
    simply not one.
    """
    try:
        values = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, json.JSONDecodeError):
        return None
    return values if isinstance(values, dict) else None


def development_packs(decks: Path = REPO_DEVELOPMENT_DECKS) -> list[dict[str, Any]]:
    """Every development pack's manifest, from the repository.

    Raises:
        GuardError: there is none, or one is unreadable, or has no id or no
            provenance, so a copy of it could not be recognised.
    """
    names = packs_in(decks)
    if not names:
        message = f"archive-guard: no development pack in {decks} to recognise a copy by (docs/adr/0016)"
        raise GuardError(message)
    found: list[dict[str, Any]] = []
    for name in names:
        path = decks / name / MANIFEST
        values = read_manifest(path)
        if values is None or not values.get("id") or not isinstance(values.get("provenance"), dict):
            message = f"archive-guard: cannot read the development pack {path}'s id and provenance (docs/adr/0016)"
            raise GuardError(message)
        found.append(values)
    return found


def is_development_pack(manifest: dict[str, Any] | None, development: list[dict[str, Any]]) -> bool:
    """Whether a manifest is a development pack's: the id of one, or any field of one's provenance."""
    if manifest is None:
        return False
    if any(manifest.get("id") == pack["id"] for pack in development):
        return True
    theirs = manifest.get("provenance")
    return isinstance(theirs, dict) and any(
        theirs.get(key) == value for pack in development for key, value in pack["provenance"].items()
    )


def check_decks(watch: Path, *, require_real_deck: bool, development: list[dict[str, Any]]) -> list[str]:
    """The watch app holds no placeholder pack, and, once armed, at least one real pack.

    ``development`` is the development packs' manifests. A pack in Decks/ is
    judged by its manifest as well as its location: a development pack moved
    there is still placeholder content (#100).
    """
    failures: list[str] = []
    if (watch / DEVELOPMENT_DECKS).exists():
        failures.append(
            f"archive-guard: the watch app holds {DEVELOPMENT_DECKS}/, the placeholder packs only Debug builds "
            "may bundle (docs/adr/0016)",
        )
    packs = packs_in(watch / REAL_DECKS)
    in_decks = {f"{REAL_DECKS}/{name}/{MANIFEST}" for name in packs}
    stray = sorted(
        manifest.parent.relative_to(watch).as_posix()
        for manifest in watch.rglob(MANIFEST)
        if manifest.relative_to(watch).as_posix() not in in_decks
        and manifest.relative_to(watch).parts[0] != DEVELOPMENT_DECKS
    )
    if stray:
        failures.append(f"archive-guard: the watch app holds a deck pack outside {REAL_DECKS}/: {stray}")
    placeholders = [
        name for name in packs if is_development_pack(read_manifest(watch / REAL_DECKS / name / MANIFEST), development)
    ]
    if placeholders:
        failures.append(
            f"archive-guard: {REAL_DECKS}/ holds a development pack ({placeholders}); it is placeholder content, "
            "never a real deck (docs/adr/0016)",
        )
    real = [name for name in packs if name not in placeholders]
    if require_real_deck and not real:
        failures.append(
            f"archive-guard: the watch app holds no real deck pack in {REAL_DECKS}/; a Release needs at least "
            "one (docs/adr/0016)",
        )
    return failures


def files_containing(directory: Path, needle: bytes) -> list[str]:
    """The files under ``directory``, relative to it, whose bytes contain ``needle``.

    Each file is read in chunks that overlap by one byte less than the needle,
    so a match that spans two chunks is still found. Symbolic links are not
    followed.
    """
    overlap = len(needle) - 1
    found: list[str] = []
    for path in sorted(directory.rglob("*")):
        if path.is_symlink() or not path.is_file():
            continue
        with path.open("rb") as stream:
            tail = b""
            while chunk := stream.read(SCAN_CHUNK):
                if needle in tail + chunk:
                    found.append(path.relative_to(directory).as_posix())
                    break
                tail = chunk[-overlap:] if overlap else b""
    return found


def check_ui_test_hook(watch: Path) -> list[str]:
    """The watch app holds no trace of any Debug-only UI-test hook (QE-8): one failure per hook found."""
    messages: list[str] = []
    for hook in UI_TEST_HOOKS:
        holders = files_containing(watch, hook.encode())
        if holders:
            messages.append(
                f"archive-guard: the watch app holds the Debug-only UI-test hook {hook} in {holders}; "
                "Release must compile it out (QE-8)"
            )
    return messages


def check_fake_entitlements(watch: Path) -> list[str]:
    """Nothing in the watch app names the Debug-only fake that says a deck is owned (docs/adr/0030)."""
    holders = files_containing(watch, FAKE_ENTITLEMENTS.encode())
    if not holders:
        return []
    message = (
        f"archive-guard: the watch app names the Debug-only {FAKE_ENTITLEMENTS} in {holders}; "
        "Release must compile it out, or a deck could be owned without a purchase (docs/adr/0030)"
    )
    return [message]


def check_storekit_products(archive: Path) -> list[str]:
    """No part of the archive holds StoreKit's test products, whatever the case of the extension (docs/adr/0036)."""
    found = sorted(
        path.relative_to(archive).as_posix()
        for path in archive.rglob("*")
        if path.name.lower().endswith(STOREKIT_SUFFIX)
    )
    if not found:
        return []
    message = (
        f"archive-guard: the archive holds StoreKit test products ({found}); "
        "they are for the StoreKit tests alone (docs/adr/0036)"
    )
    return [message]


def arming_problem(repo_decks: Path, *, armed: bool) -> str | None:
    """Why the guard must not run unarmed: the repository has real packs it would not require."""
    packs = packs_in(repo_decks)
    if armed or not packs:
        return None
    return (
        f"archive-guard: {REAL_DECKS}/ holds real deck packs ({packs}) but the real-deck check is not armed; "
        "set REAL_DECK_REQUIRED = True in scripts/ci/archive_guard.py (docs/adr/0016)"
    )


def find_container(archive: Path) -> Path:
    """The container app in the archive.

    Raises:
        GuardError: there is no archive, or no container in it.
    """
    if not archive.is_dir():
        message = f"archive-guard: no archive at {archive}"
        raise GuardError(message)
    container = archive / "Products" / "Applications" / CONTAINER
    if not container.is_dir():
        message = f"archive-guard: container {CONTAINER} missing from archive"
        raise GuardError(message)
    return container


def inspect(
    archive: Path,
    *,
    bundle_id: str,
    budget: int = BUDGET_BYTES,
    require_real_deck: bool = REAL_DECK_REQUIRED,
    development_decks: Path = REPO_DEVELOPMENT_DECKS,
) -> Report:
    """Run every check on ``archive``; return the failures and the watch app's size.

    ``development_decks`` holds the development packs, whose manifests a copy
    of one in Decks/ is recognised by.
    """
    report = Report()
    try:
        container = find_container(archive)
        report.container_entries = sorted(entry.name for entry in container.iterdir())
        report.failures += check_archive_info(archive)
        report.failures += check_container(container, bundle_id)
        watch = find_watch_app(container)
        report.failures += check_watch_app(watch, bundle_id)
        report.failures += check_widget_extension(watch, bundle_id)
        report.failures += check_offline(watch)
        report.failures += check_decks(
            watch,
            require_real_deck=require_real_deck,
            development=development_packs(development_decks),
        )
        report.failures += check_ui_test_hook(watch)
        report.failures += check_fake_entitlements(watch)
        report.failures += check_storekit_products(archive)
    except GuardError as error:
        report.failures.append(str(error))
        return report
    report.watch_bytes = apparent_size(watch)
    if report.watch_bytes > budget:
        report.failures.append(
            f"archive-guard: the watch app is {megabytes(report.watch_bytes)}, over the {budget // MEGABYTE} MB "
            f"budget ({budget:,} bytes, NFR-4)",
        )
    return report


def main(argv: list[str] | None = None, repo_decks: Path = REPO_DECKS) -> int:
    """Entry point: print the outcome and return the process exit code."""
    arguments = argparse.ArgumentParser(description=__doc__.splitlines()[0] if __doc__ else None)
    arguments.add_argument("archive", type=Path, help="the .xcarchive to inspect")
    arguments.add_argument("--bundle-id", help="the container's bundle identifier (default: Identity.xcconfig)")
    arguments.add_argument("--budget", type=int, default=BUDGET_BYTES, help="the size budget in bytes")
    arguments.add_argument(
        "--require-real-deck",
        action="store_true",
        help=f"require a real deck pack even while REAL_DECK_REQUIRED is {REAL_DECK_REQUIRED}",
    )
    options = arguments.parse_args(argv)
    armed = REAL_DECK_REQUIRED or options.require_real_deck
    problem = arming_problem(repo_decks, armed=armed)
    if problem is not None:
        print(problem, file=sys.stderr)
        return 1
    try:
        bundle_id = options.bundle_id or configured_bundle_id()
    except GuardError as error:
        print(error, file=sys.stderr)
        return 1
    report = inspect(options.archive, bundle_id=bundle_id, budget=options.budget, require_real_deck=armed)
    if report.container_entries:
        print(f"archive-guard: {CONTAINER} holds {report.container_entries}")
    if report.watch_bytes is not None:
        print(
            f"archive-guard: the watch app is {megabytes(report.watch_bytes)} of the "
            f"{options.budget // MEGABYTE} MB budget ({options.budget:,} bytes; uncompressed, before thinning)",
        )
    if report.failures:
        for failure in report.failures:
            print(failure, file=sys.stderr)
        return 1
    print(
        f"archive-guard: passed: {CONTAINER} is the watch-only stub, the watch app is embedded in "
        f"{CONTAINER}/{WATCH_DIR}/ with its widget extension, each with its privacy manifest, it is within budget, "
        "and it holds no development pack, no UI-test hook, no fake entitlements, no StoreKit test products "
        "and no networking.",
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
