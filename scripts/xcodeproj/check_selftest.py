#!/usr/bin/env python3
"""Prove that scripts/xcodeproj/check.py catches what it claims to catch.

Each case copies the committed project, the App/Config xcconfig files, the app
icon and the Swift file that names the App Group into a scratch directory,
breaks one invariant, and runs the checker. A case passes only if the checker
reports a failure containing that case's message. The untouched copy must pass,
so the checker is shown to tell the two apart.

Every edit has to change the file: an edit whose text is not there fails the
self-test, so a regenerated project cannot quietly turn a case into a no-op.

Usage: scripts/xcodeproj/check_selftest.py
"""

from __future__ import annotations

import re
import shutil
import struct
import sys
import tempfile
import zlib
from dataclasses import dataclass
from pathlib import Path
from typing import TYPE_CHECKING

# Python puts this script's directory first on sys.path, so the sibling module imports.
import check

if TYPE_CHECKING:
    from collections.abc import Callable

PBXPROJ = Path(check.PROJECT_NAME) / "project.pbxproj"
SCHEME = Path(check.PROJECT_NAME) / "xcshareddata" / "xcschemes" / f"{check.SCHEME_NAME}.xcscheme"
CONTAINER_SCHEME = Path(check.PROJECT_NAME) / "xcshareddata" / "xcschemes" / f"{check.CONTAINER_SCHEME_NAME}.xcscheme"
# The Swift file that names the App Group, from the scratch App directory.
GROUP_CODE = Path("..") / check.GROUP_SOURCE
# The app icon's image and the list that names it, from the scratch App directory.
ICON = check.ICON_SET / "AppIcon.png"
ICON_CONTENTS = check.ICON_SET / "Contents.json"
# Where the fields of a PNG's first chunk start: the signature is 8 bytes, the
# chunk's length and name 8 more, then width, height, bit depth, colour type.
PNG_WIDTH, PNG_COLOR_TYPE, PNG_HEADER_END = 16, 25, 33
# One test target's TestableReference in the scheme, whole; and the same with
# its `skipped` value split out. A BuildableReference's attributes hold no '>'.
TESTABLE = (
    r'<TestableReference[^>]*>\s*<BuildableReference[^>]*BlueprintName = "{name}"[^>]*>\s*'
    r"</BuildableReference>\s*</TestableReference>\s*"
)
SKIPPABLE = r'(<TestableReference\s+skipped = )"NO"([^>]*>\s*<BuildableReference[^>]*BlueprintName = "{name}")'


class SelfTestError(Exception):
    """A case could not be set up: the text it edits is not in the project."""


def replace(relative: Path, old: str, new: str) -> Callable[[Path], None]:
    """Return an edit that replaces every ``old`` with ``new`` in one file."""

    def edit(app_dir: Path) -> None:
        path = app_dir / relative
        text = path.read_text(encoding="utf-8")
        if old not in text:
            message = f"{relative}: {old!r} not found"
            raise SelfTestError(message)
        path.write_text(text.replace(old, new), encoding="utf-8")

    return edit


def substitute(relative: Path, pattern: str, new: str) -> Callable[[Path], None]:
    """Return an edit that replaces every match of a regular expression in one file."""

    def edit(app_dir: Path) -> None:
        path = app_dir / relative
        text, count = re.subn(pattern, new, path.read_text(encoding="utf-8"))
        if count == 0:
            message = f"{relative}: /{pattern}/ not found"
            raise SelfTestError(message)
        path.write_text(text, encoding="utf-8")

    return edit


def delete(relative: Path) -> Callable[[Path], None]:
    """Return an edit that deletes one file."""

    def edit(app_dir: Path) -> None:
        (app_dir / relative).unlink()

    return edit


def write_large_file(app_dir: Path) -> None:
    """Put a file over the size limit inside the project."""
    (app_dir / check.PROJECT_NAME / "large.bin").write_bytes(b"\0" * (check.MAX_FILE_BYTES + 1))


def patch_icon(offset: int, new: bytes) -> Callable[[Path], None]:
    """Return an edit that overwrites bytes of the app icon, whose header is at a fixed place in any PNG."""

    def edit(app_dir: Path) -> None:
        image = app_dir / ICON
        data = image.read_bytes()
        patched = data[:offset] + new + data[offset + len(new) :]
        if patched == data:
            message = f"{ICON}: already {new!r} at {offset}"
            raise SelfTestError(message)
        image.write_bytes(patched)

    return edit


def add_icon_transparency(app_dir: Path) -> None:
    """Give the app icon a tRNS chunk, which marks one colour of an RGB image as transparent."""
    image = app_dir / ICON
    chunk = b"tRNS" + bytes(6)
    length, checksum = struct.pack(">I", 6), struct.pack(">I", zlib.crc32(chunk))
    data = image.read_bytes()
    image.write_bytes(data[:PNG_HEADER_END] + length + chunk + checksum + data[PNG_HEADER_END:])


@dataclass(frozen=True)
class Case:
    """One broken invariant and the message the checker must give for it."""

    name: str
    edit: Callable[[Path], None]
    expected: str


CONTAINER_TARGET_LINE = '/* Build configuration list for PBXNativeTarget "ChronoTarot" */;'
WIDGETS_INFO = Path(check.CONFIG_DIR) / "ChronoTarot Widgets-Info.plist"
WIDGETS_ENTITLEMENTS = Path(check.CONFIG_DIR) / "ChronoTarot Widgets.entitlements"
WATCH_ENTITLEMENTS = Path(check.CONFIG_DIR) / "ChronoTarot Watch App.entitlements"
COMPILER = Path(check.COMPILER_CONFIG)
PROJECT_CONFIG = Path(check.PROJECT_CONFIG)
EXTRA_ID = "0123456789ABCDEF0123ABCD"


def add_container_phase(phase: str) -> Callable[[Path], None]:
    """Return an edit that adds a build phase object and lists it in the container's build phases.

    Only the container lists the "Embed Watch Content" phase among its build
    phases, so the new phase lands on the container and on no other target.
    """
    add_object = replace(PBXPROJ, "\tobjects = {\n", f"\tobjects = {{\n\t\t{EXTRA_ID} /* Extra */ = {phase};\n")
    add_to_container = substitute(
        PBXPROJ,
        r"(?m)^(\t+[0-9A-F]{24} /\* Embed Watch Content \*/,\n)",
        rf"\g<1>\t\t\t\t{EXTRA_ID} /* Extra */,\n",
    )

    def edit(app_dir: Path) -> None:
        add_object(app_dir)
        add_to_container(app_dir)

    return edit


def link_framework_in_widgets(app_dir: Path) -> None:
    """Add an SDK framework to the widget extension's Frameworks phase, beside the Widgets product."""
    add_objects = replace(
        PBXPROJ,
        "\tobjects = {\n",
        "\tobjects = {\n"
        f"\t\t{EXTRA_ID} /* Network.framework in Frameworks */ = "
        "{isa = PBXBuildFile; fileRef = 0123456789ABCDEF0123ABCE /* Network.framework */; };\n"
        "\t\t0123456789ABCDEF0123ABCE /* Network.framework */ = {isa = PBXFileReference; "
        "lastKnownFileType = wrapper.framework; name = Network.framework; "
        "path = System/Library/Frameworks/Network.framework; sourceTree = SDKROOT; };\n",
    )
    add_to_widgets = substitute(
        PBXPROJ,
        r"(?m)^(\t+[0-9A-F]{24} /\* Widgets in Frameworks \*/,\n)",
        rf"\g<1>\t\t\t\t{EXTRA_ID} /* Network.framework in Frameworks */,\n",
    )
    add_objects(app_dir)
    add_to_widgets(app_dir)


def turn_off(setting: str) -> Case:
    """A case where Compiler.xcconfig turns one strict setting off."""
    value = check.STRICT_SETTINGS[setting]
    off = "5" if setting == "SWIFT_VERSION" else "NO"
    return Case(
        f"Compiler.xcconfig sets {setting} = {off}",
        substitute(COMPILER, rf"(?m)^{setting} = {value}$", f"{setting} = {off}"),
        f"the xcconfig files set {setting} to '{off}', expected '{value}'",
    )


CASES = [
    Case(
        "the container is not a watchapp2-container",
        replace(PBXPROJ, f'"{check.CONTAINER_TYPE}"', f'"{check.WATCH_APP_TYPE}"'),
        f"expected one target of type {check.CONTAINER_TYPE}, found 0",
    ),
    Case(
        "the UI tests are unit tests",
        replace(PBXPROJ, f'"{check.UI_TEST_TYPE}"', '"com.apple.product-type.bundle.unit-test"'),
        f"expected one target of type {check.UI_TEST_TYPE}, found 0",
    ),
    # The widget extension (docs/adr/0028, #50).
    Case(
        "the widget extension is not an app extension",
        replace(PBXPROJ, f'"{check.WIDGETS_TYPE}"', '"com.apple.product-type.bundle"'),
        f"expected one target of type {check.WIDGETS_TYPE}, found 0",
    ),
    Case(
        "the widget extension's bundle ID is set in the project",
        replace(PBXPROJ, '"$(CHRONOTAROT_BUNDLE_ID).watchkitapp.widgets";', "com.example.widgets;"),
        "PRODUCT_BUNDLE_IDENTIFIER is 'com.example.widgets', expected '$(CHRONOTAROT_BUNDLE_ID).watchkitapp.widgets'",
    ),
    Case(
        "the widget extension links AppShell instead of Widgets",
        replace(PBXPROJ, f"productName = {check.WIDGETS_PRODUCT};", "productName = AppShell;"),
        "the widget extension links the package products ['AppShell']",
    ),
    Case(
        "the widget extension links an SDK framework",
        link_framework_in_widgets,
        "the widget extension links ['System/Library/Frameworks/Network.framework']",
    ),
    Case(
        "the watch app does not embed the widget extension",
        replace(PBXPROJ, f"dstSubfolderSpec = {check.PLUGINS_SPEC};", "dstSubfolderSpec = 7;"),
        "the watch app does not embed the widget extension in PlugIns",
    ),
    Case(
        "the widget extension names another extension point",
        replace(WIDGETS_INFO, check.WIDGET_EXTENSION_POINT, "com.apple.watchkit"),
        f"NSExtensionPointIdentifier is 'com.apple.watchkit', expected '{check.WIDGET_EXTENSION_POINT}'",
    ),
    Case(
        "the widget extension's Info.plist is missing",
        delete(WIDGETS_INFO),
        "the widget extension's Info.plist: cannot read",
    ),
    Case(
        "the widget extension's entitlements name another App Group",
        replace(WIDGETS_ENTITLEMENTS, check.APP_GROUP_REFERENCE, "group.com.example.other"),
        "target 'ChronoTarot Widgets''s entitlements name the App Groups ['group.com.example.other']",
    ),
    Case(
        "the watch app's entitlements name a second App Group",
        replace(
            WATCH_ENTITLEMENTS,
            f"<string>{check.APP_GROUP_REFERENCE}</string>",
            f"<string>{check.APP_GROUP_REFERENCE}</string>\n\t\t<string>group.com.example.other</string>",
        ),
        "target 'ChronoTarot Watch App''s entitlements name the App Groups",
    ),
    Case(
        "the widget extension's entitlements are missing",
        delete(WIDGETS_ENTITLEMENTS),
        "target 'ChronoTarot Widgets''s entitlements: cannot read",
    ),
    Case(
        "the widget extension has no entitlements file",
        substitute(PBXPROJ, r'\t*CODE_SIGN_ENTITLEMENTS = "Config/ChronoTarot Widgets\.entitlements";\n', ""),
        "target 'ChronoTarot Widgets' must set CODE_SIGN_ENTITLEMENTS to one file in every configuration",
    ),
    Case(
        "the container has sources",
        replace(
            PBXPROJ,
            CONTAINER_TARGET_LINE,
            CONTAINER_TARGET_LINE + "\n\t\t\tfileSystemSynchronizedGroups = (0123456789ABCDEF01234567,);",
        ),
        "the iOS container has sources",
    ),
    Case(
        "the container does not embed the watch app",
        replace(PBXPROJ, f'dstPath = "{check.WATCH_CONTENT_PATH}";', 'dstPath = "";'),
        "the iOS container does not embed the watch app",
    ),
    Case(
        "the watch app targets watchOS 11",
        replace(PBXPROJ, "WATCHOS_DEPLOYMENT_TARGET = 26.0;", "WATCHOS_DEPLOYMENT_TARGET = 11.0;"),
        "WATCHOS_DEPLOYMENT_TARGET is '11.0', expected '26.0'",
    ),
    Case(
        "the watch app is not watch-only",
        replace(PBXPROJ, "INFOPLIST_KEY_WKWatchOnly = YES;", "INFOPLIST_KEY_WKWatchOnly = NO;"),
        "INFOPLIST_KEY_WKWatchOnly is 'NO', expected 'YES'",
    ),
    Case(
        "the watch app's bundle ID is set in the project",
        replace(PBXPROJ, '"$(CHRONOTAROT_BUNDLE_ID).watchkitapp";', "com.example.watchkitapp;"),
        "PRODUCT_BUNDLE_IDENTIFIER is 'com.example.watchkitapp'",
    ),
    Case(
        "the container's bundle ID is set in the project",
        replace(
            PBXPROJ,
            'PRODUCT_BUNDLE_IDENTIFIER = "$(CHRONOTAROT_BUNDLE_ID)";',
            "PRODUCT_BUNDLE_IDENTIFIER = com.example;",
        ),
        "PRODUCT_BUNDLE_IDENTIFIER is 'com.example'",
    ),
    Case(
        "the project configurations are not based on Project.xcconfig",
        substitute(PBXPROJ, r"\t*baseConfigurationReference = [0-9A-F]+ /\* Project\.xcconfig \*/;\n", ""),
        "every project configuration must be based on Project.xcconfig",
    ),
    Case(
        "the code opens an App Group the entitlement does not name",
        replace(GROUP_CODE, '"group.com.creekmasons.ChronoTarot"', '"group.com.creekmasons.ChronoTarot.old"'),
        "the App Group drifted",
    ),
    Case(
        "the entitlement's App Group is renamed without the code",
        replace(Path(check.IDENTITY_CONFIG), "= group.$(", "= group.renamed.$("),
        "the App Group drifted",
    ),
    Case(
        "the bundle ID changes, and with it the derived App Group, without the code",
        replace(Path(check.IDENTITY_CONFIG), "= com.creekmasons.ChronoTarot", "= com.example.ChronoTarot"),
        "the App Group drifted",
    ),
    Case(
        "Identity.xcconfig does not set the App Group",
        substitute(Path(check.IDENTITY_CONFIG), rf"(?m)^{check.APP_GROUP_SETTING} = .*$", ""),
        f"does not set {check.APP_GROUP_SETTING}",
    ),
    Case(
        "the App Group names a setting that is not set",
        replace(Path(check.IDENTITY_CONFIG), "group.$(CHRONOTAROT_BUNDLE_ID)", "group.$(CHRONOTAROT_MISSING)"),
        "names a setting that is not set",
    ),
    Case(
        "the code no longer names the App Group",
        substitute(GROUP_CODE, r"static let appGroup = ", "static let groupName = "),
        "must name appGroup exactly once, found 0",
    ),
    Case(
        "Identity.xcconfig does not set the bundle ID",
        substitute(Path(check.IDENTITY_CONFIG), rf"(?m)^{check.BUNDLE_ID_SETTING} = .*$", ""),
        f"must set {check.BUNDLE_ID_SETTING} exactly once, found 0",
    ),
    Case(
        "Identity.xcconfig sets a bundle ID that is not reverse DNS",
        substitute(
            Path(check.IDENTITY_CONFIG),
            rf"(?m)^{check.BUNDLE_ID_SETTING} = .*$",
            f"{check.BUNDLE_ID_SETTING} = ChronoTarot",
        ),
        "is not a reverse-DNS bundle identifier",
    ),
    Case(
        "the watch app does not link AppShell",
        replace(PBXPROJ, f"productName = {check.PACKAGE_PRODUCT};", "productName = Elsewhere;"),
        f"does not link the package product {check.PACKAGE_PRODUCT}",
    ),
    Case(
        "the package is somewhere else",
        replace(PBXPROJ, f"relativePath = {check.PACKAGE_PATH};", "relativePath = ../Elsewhere;"),
        f"expected one local package at {check.PACKAGE_PATH!r}",
    ),
    Case(
        "the project format is newer than Xcode 16.0 reads",
        replace(PBXPROJ, "objectVersion = 77;", "objectVersion = 90;"),
        "objectVersion is '90'",
    ),
    Case(
        "the project file is truncated",
        substitute(PBXPROJ, r"(?s)rootObject = .*\Z", ""),
        "is not a readable project file",
    ),
    Case(
        "the scheme builds the container",
        substitute(SCHEME, r'BlueprintName = "ChronoTarot Watch App"', 'BlueprintName = "ChronoTarot"'),
        "names the iOS container",
    ),
    Case(
        "the scheme is missing",
        delete(SCHEME),
        f"shared scheme '{check.SCHEME_NAME}.xcscheme' not found",
    ),
    # The package's unit tests run on each watchOS leg, not only on the Mac host (#73).
    Case(
        "the scheme does not test one of the package's test targets",
        substitute(SCHEME, TESTABLE.format(name="TarotCoreTests"), ""),
        f"the scheme '{check.SCHEME_NAME}' does not run TarotCoreTests",
    ),
    Case(
        "the scheme skips one of the package's test targets",
        substitute(SCHEME, SKIPPABLE.format(name="JournalTests"), r'\1"YES"\2'),
        f"the scheme '{check.SCHEME_NAME}' does not run JournalTests",
    ),
    Case(
        "the scheme does not test the UI tests",
        substitute(SCHEME, TESTABLE.format(name="ChronoTarotUITests"), ""),
        f"the scheme '{check.SCHEME_NAME}' does not run ChronoTarotUITests",
    ),
    # The container's scheme, which scripts/archive-guard.sh archives (#17).
    Case(
        "the container scheme is missing",
        delete(CONTAINER_SCHEME),
        f"shared scheme '{check.CONTAINER_SCHEME_NAME}.xcscheme' not found",
    ),
    Case(
        "the container scheme does not archive the container",
        replace(CONTAINER_SCHEME, 'buildForArchiving = "YES"', 'buildForArchiving = "NO"'),
        f"the scheme '{check.CONTAINER_SCHEME_NAME}' does not archive the iOS container",
    ),
    Case(
        "the container scheme builds the container for testing",
        replace(CONTAINER_SCHEME, 'buildForTesting = "NO"', 'buildForTesting = "YES"'),
        f"the scheme '{check.CONTAINER_SCHEME_NAME}' builds the iOS container for testing",
    ),
    # scripts/archive-guard.sh archives whatever the Archive action names, so
    # the pin is what keeps DevelopmentDecks/ out of a shipped archive (#100).
    Case(
        "the container scheme archives in Debug",
        replace(
            CONTAINER_SCHEME,
            '<ArchiveAction\n      buildConfiguration = "Release"',
            '<ArchiveAction\n      buildConfiguration = "Debug"',
        ),
        f"the scheme '{check.CONTAINER_SCHEME_NAME}' archives in 'Debug', expected 'Release'",
    ),
    Case(
        "the container scheme has no Archive action",
        substitute(CONTAINER_SCHEME, r"(?s)\s*<ArchiveAction.*?</ArchiveAction>", ""),
        f"the scheme '{check.CONTAINER_SCHEME_NAME}' archives in None, expected 'Release'",
    ),
    Case(
        "the container scheme archives another target",
        substitute(CONTAINER_SCHEME, r'BlueprintIdentifier = "[0-9A-F]+"', f'BlueprintIdentifier = "{EXTRA_ID}"'),
        f"the scheme '{check.CONTAINER_SCHEME_NAME}' does not archive the iOS container",
    ),
    Case(
        "a file in the project is over the size limit",
        write_large_file,
        f"over {check.MAX_FILE_BYTES}",
    ),
    # The container may have no build phase but the watch-app embed (#67).
    Case(
        "the container has a Resources phase with files",
        add_container_phase(
            "{isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; "
            "files = (0123456789ABCDEF0123ABCE,); runOnlyForDeploymentPostprocessing = 0; }"
        ),
        "the iOS container has a PBXResourcesBuildPhase",
    ),
    Case(
        "the container has a Run Script phase",
        add_container_phase(
            '{isa = PBXShellScriptBuildPhase; buildActionMask = 2147483647; files = (); name = "Run Script"; '
            'runOnlyForDeploymentPostprocessing = 0; shellPath = /bin/sh; shellScript = "echo container"; }'
        ),
        "the iOS container has a PBXShellScriptBuildPhase ('Run Script')",
    ),
    Case(
        "the container has a second copy phase",
        add_container_phase(
            '{isa = PBXCopyFilesBuildPhase; buildActionMask = 2147483647; dstPath = ""; dstSubfolderSpec = 7; '
            'files = (); name = "Copy Extra"; runOnlyForDeploymentPostprocessing = 0; }'
        ),
        "the iOS container has a PBXCopyFilesBuildPhase ('Copy Extra')",
    ),
    Case(
        "the container has a Frameworks phase",
        add_container_phase(
            "{isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); "
            "runOnlyForDeploymentPostprocessing = 0; }"
        ),
        "the iOS container has a PBXFrameworksBuildPhase",
    ),
    Case(
        "the container's embed phase copies something besides the watch app",
        substitute(
            PBXPROJ,
            r"(?m)^(\t+[0-9A-F]{24} /\* ChronoTarot Watch App\.app in Embed Watch Content \*/,\n)",
            r"\g<1>\t\t\t\t0123456789ABCDEF0123ABCF /* Extra in Embed Watch Content */,\n",
        ),
        "the iOS container copies something besides the watch app",
    ),
    # The strict compiler settings live in the xcconfig files only (QE-1 to QE-4, #15 and #67).
    *(turn_off(setting) for setting in check.STRICT_SETTINGS),
    Case(
        "Project.xcconfig does not include Compiler.xcconfig",
        replace(PROJECT_CONFIG, '#include "Compiler.xcconfig"\n', ""),
        "the xcconfig files set SWIFT_VERSION to None, expected '6'",
    ),
    Case(
        "Compiler.xcconfig sets a different language mode for the simulator",
        replace(COMPILER, "SWIFT_VERSION = 6\n", "SWIFT_VERSION = 6\nSWIFT_VERSION[sdk=watchsimulator*] = 5\n"),
        "Compiler.xcconfig sets SWIFT_VERSION[sdk=watchsimulator*]",
    ),
    Case(
        "Compiler.xcconfig passes its own Swift flags",
        replace(COMPILER, "SWIFT_VERSION = 6\n", "SWIFT_VERSION = 6\nOTHER_SWIFT_FLAGS = -swift-version 5\n"),
        "Compiler.xcconfig sets OTHER_SWIFT_FLAGS",
    ),
    # Silencing actool would let catalog warnings past the strict build (QE-2).
    Case(
        "Compiler.xcconfig silences the asset catalog compiler",
        replace(COMPILER, "SWIFT_VERSION = 6\n", "SWIFT_VERSION = 6\nASSETCATALOG_WARNINGS = NO\n"),
        "Compiler.xcconfig sets ASSETCATALOG_WARNINGS",
    ),
    Case(
        "the watch app silences the asset catalog compiler in the project file",
        replace(
            PBXPROJ,
            "INFOPLIST_KEY_WKWatchOnly = YES;",
            "INFOPLIST_KEY_WKWatchOnly = YES;\n\t\t\t\tASSETCATALOG_WARNINGS = NO;",
        ),
        "target 'ChronoTarot Watch App' (Debug) sets ASSETCATALOG_WARNINGS in the project file; "
        "it could undo the strict compiler settings, so it may not be set anywhere",
    ),
    Case(
        "Compiler.xcconfig inhibits all C warnings",
        replace(COMPILER, "SWIFT_VERSION = 6\n", "SWIFT_VERSION = 6\nGCC_WARN_INHIBIT_ALL_WARNINGS = YES\n"),
        "Compiler.xcconfig sets GCC_WARN_INHIBIT_ALL_WARNINGS",
    ),
    Case(
        "the project inhibits all C warnings in the project file",
        replace(
            PBXPROJ,
            "CURRENT_PROJECT_VERSION = 1;",
            "CURRENT_PROJECT_VERSION = 1;\n\t\t\t\tGCC_WARN_INHIBIT_ALL_WARNINGS = YES;",
        ),
        "the project (Debug) sets GCC_WARN_INHIBIT_ALL_WARNINGS in the project file; "
        "it could undo the strict compiler settings, so it may not be set anywhere",
    ),
    # A strict setting in the project file is sent to the xcconfig that owns it (#77).
    Case(
        "the project sets the language mode in the project file",
        replace(
            PBXPROJ,
            "CURRENT_PROJECT_VERSION = 1;",
            "CURRENT_PROJECT_VERSION = 1;\n\t\t\t\tSWIFT_VERSION = 6;",
        ),
        f"the project (Debug) sets SWIFT_VERSION in the project file; it belongs in App/{check.COMPILER_CONFIG}",
    ),
    Case(
        "the watch app sets its language mode in the project file",
        replace(
            PBXPROJ,
            "INFOPLIST_KEY_WKWatchOnly = YES;",
            "INFOPLIST_KEY_WKWatchOnly = YES;\n\t\t\t\tSWIFT_VERSION = 5.0;",
        ),
        "target 'ChronoTarot Watch App' (Debug) sets SWIFT_VERSION in the project file",
    ),
    Case(
        "the project turns warnings as errors off in the project file",
        replace(
            PBXPROJ,
            "CURRENT_PROJECT_VERSION = 1;",
            "CURRENT_PROJECT_VERSION = 1;\n\t\t\t\tSWIFT_TREAT_WARNINGS_AS_ERRORS = NO;",
        ),
        "the project (Debug) sets SWIFT_TREAT_WARNINGS_AS_ERRORS in the project file",
    ),
    Case(
        "the UI tests pass their own Swift flags in the project file",
        replace(
            PBXPROJ,
            'TEST_TARGET_NAME = "ChronoTarot Watch App";',
            'TEST_TARGET_NAME = "ChronoTarot Watch App";\n\t\t\t\tOTHER_SWIFT_FLAGS = "-swift-version 5";',
        ),
        "target 'ChronoTarotUITests' (Debug) sets OTHER_SWIFT_FLAGS in the project file",
    ),
    Case(
        "the watch app has an xcconfig of its own",
        replace(
            PBXPROJ,
            "buildSettings = {\n\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME",
            f"baseConfigurationReference = {EXTRA_ID};\n"
            "\t\t\tbuildSettings = {\n\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME",
        ),
        "target 'ChronoTarot Watch App' (Debug) has an xcconfig of its own",
    ),
    Case("the app icon is gone", delete(ICON), "the app icon AppIcon.png not found"),
    Case("the app icon set is gone", delete(ICON_CONTENTS), "AppIcon.appiconset/Contents.json not found"),
    Case(
        "the app icon set names no image, as before #70",
        substitute(ICON_CONTENTS, r'\s*"filename" : "AppIcon\.png",', ""),
        "must name exactly one image file, found [None]",
    ),
    Case(
        "the app icon set is not JSON",
        replace(ICON_CONTENTS, '"images" : [', '"images" : '),
        "AppIcon.appiconset/Contents.json is not readable",
    ),
    Case(
        "the app icon set has no images",
        replace(ICON_CONTENTS, '"images"', '"pictures"'),
        "it holds no list of images",
    ),
    Case("the app icon is not a PNG", patch_icon(0, b"JFIF"), "the app icon AppIcon.png is not a PNG"),
    Case(
        "the app icon is the wrong size",
        patch_icon(PNG_WIDTH, struct.pack(">I", 512)),
        "the app icon is 512 by 1024 pixels",
    ),
    Case(
        "the app icon has an alpha channel",
        patch_icon(PNG_COLOR_TYPE, b"\x06"),
        "the app icon must be an RGB PNG with no transparency",
    ),
    Case(
        "the app icon has a transparent colour",
        add_icon_transparency,
        "the app icon must be an RGB PNG with no transparency",
    ),
]


def copy_app(source: Path, destination: Path) -> Path:
    """Copy the project, the xcconfig files, the app icon and the Swift file naming the App Group into scratch."""
    app_dir = destination / "App"
    shutil.copytree(
        source / check.PROJECT_NAME, app_dir / check.PROJECT_NAME, ignore=shutil.ignore_patterns("xcuserdata")
    )
    shutil.copytree(source / check.CONFIG_DIR, app_dir / check.CONFIG_DIR)
    shutil.copytree(source / check.ICON_SET, app_dir / check.ICON_SET)
    group_code = destination / check.GROUP_SOURCE
    group_code.parent.mkdir(parents=True)
    shutil.copy2(source.parent / check.GROUP_SOURCE, group_code)
    return app_dir


def run_case(source: Path, case: Case) -> str | None:
    """Run one case; return why it failed, or None when the checker caught it."""
    with tempfile.TemporaryDirectory() as scratch:
        app_dir = copy_app(source, Path(scratch))
        try:
            case.edit(app_dir)
        except SelfTestError as error:
            return f"{case.name}: could not break the project: {error}"
        failures = check.check(app_dir)
    if not any(case.expected in failure for failure in failures):
        return f"{case.name}: expected a failure containing {case.expected!r}, got {failures}"
    return None


def main() -> int:
    """Entry point: print the outcome and return the process exit code."""
    source = check.ROOT / "App"
    problems: list[str] = []
    with tempfile.TemporaryDirectory() as scratch:
        baseline = check.check(copy_app(source, Path(scratch)))
    problems += [f"the untouched project fails: {failure}" for failure in baseline]
    problems += [problem for case in CASES if (problem := run_case(source, case)) is not None]
    if problems:
        print(f"Xcode project check self-test failed ({len(problems)}):", file=sys.stderr)
        for problem in problems:
            print(f"  {problem}", file=sys.stderr)
        return 1
    print(f"Xcode project check self-test passed: the project passes, and all {len(CASES)} broken copies fail.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
