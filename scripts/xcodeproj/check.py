#!/usr/bin/env python3
"""Check that App/ChronoTarot.xcodeproj keeps the shape the spec requires.

The project is generated from App/project.yml (ADR-0010), and this script reads
the generated files, so it checks what Xcode will actually open. It needs only
the Python standard library, so it runs in the Linux gate as well as on a Mac.

What it checks (docs/SPEC.md sections 5, 9.1 and 13.5):

* Exactly six targets: the watch app, the widget extension, the iOS
  container, the UI tests, the StoreKit tests, and the empty watch app those
  tests run in.
* The watch app is a single-target watchOS application, watch-only, with
  deployment target watchOS 26.0 (ADR-0001), and links ``AppShell`` from the
  local ChronoTarotKit package.
* The widget extension (docs/adr/0028) is a watchOS app extension with
  deployment target watchOS 26.0 and the bundle identifier
  ``<id>.watchkitapp.widgets``. It links the package product ``Widgets`` and
  nothing else: no AppShell, so no feature, and no framework, so nothing that
  could reach the network (non-negotiable 2). Its Info.plist names the
  WidgetKit extension point, and the watch app embeds it in ``PlugIns``
  (``dstSubfolderSpec`` 13), where the system finds a watch app's widgets.
* The watch app and the widget extension each name exactly one App Group in
  their entitlements, ``$(CHRONOTAROT_APP_GROUP)``, so the widget reads the
  journal the app writes (docs/adr/0024).
* The container is a ``watchapp2-container`` with no sources and no build
  phase but the one that embeds the watch app in
  ``$(CONTENTS_FOLDER_PATH)/Watch`` (REL-9): no resources, scripts, frameworks
  or other copy phases.
* Every project configuration is based on App/Config/Project.xcconfig, and no
  target has an xcconfig of its own. Both bundle identifiers come from the one
  setting in App/Config/Identity.xcconfig, which Project.xcconfig includes.
* The strict compiler settings (docs/SPEC.md 12.2) are set in the xcconfig
  files and nowhere in the project file (QE-4): Swift 6 language mode for every
  target (QE-1), warnings as errors (QE-2), and the three upcoming features
  (QE-3). Neither may set ``OTHER_SWIFT_FLAGS`` or the other settings that
  could undo them, but for one value of it on one target: ``StoreKitTests``
  names Apple's folder of test frameworks as a system folder, because a header
  in it uses a type Apple has deprecated (docs/adr/0036). Any other value, one
  flag more, or the same value on another target fails.
* The StoreKit tests and their host never reach the app (docs/adr/0036): no
  other target depends on them or holds their products or the StoreKit
  products file, the app's and the container's schemes never name them, and
  their own scheme builds them for testing alone and runs the tests. The
  host's bundle identifier does not end in ``.watchkitapp``, which StoreKit
  takes for a companion's on watchOS 26, where the tests run (#253).
* ``App/Products.storekit`` sells, as non-consumables, exactly the products
  that the premium packs' manifests in ``Decks/`` and ``DevelopmentDecks/``
  name (IAP-1, IAP-9).
* The shared watch scheme never names the container (REL-11).
* The shared watch scheme's test action runs the UI tests and every test
  target of ChronoTarotKit, none of them skipped, so ``xcodebuild test`` runs
  the package's unit tests on each watchOS simulator leg, not only on the Mac
  host (ADR-0001, #73). The package's test targets are the directories under
  Packages/ChronoTarotKit/Tests.
* A shared ``ChronoTarot`` scheme archives the container, and only archives it:
  it never builds the container for testing or running (REL-11). Xcode makes
  no scheme for a ``watchapp2-container`` on its own, and
  scripts/archive-guard.sh archives this one (REL-10). Its Archive action is
  Release: the guard archives in whatever configuration that action names, as
  an Organizer archive does, so this pin is what keeps Debug-only content such
  as ``DevelopmentDecks/`` out of a shipped archive (docs/adr/0016, #100).
* The App Group the watch app's entitlement names, ``CHRONOTAROT_APP_GROUP``
  in App/Config/Identity.xcconfig with its settings expanded, is the very
  string the app's and the widget's code opens, ``appGroup`` in Journal's
  JournalLocation.swift (docs/adr/0024, docs/adr/0033). The two are written in two
  languages and nothing at build time joins them, so a rename of one alone
  would build, sign and ship an app that cannot reach its own journal.
* The watch app's icon set names its one watchOS image, and that file is an
  opaque 1024 by 1024 RGB PNG. App Store Connect refuses a build with no icon
  or with one that has an alpha channel, long after CI is green (#70).
* The project format is one Xcode 16 and later can read, and no file in the
  project is over the 250 KB limit of check-added-large-files.

Usage: scripts/xcodeproj/check.py [--app-dir DIR]
"""

from __future__ import annotations

import argparse
import json
import plistlib
import re
import struct
import sys
from dataclasses import dataclass
from pathlib import Path
from xml.parsers import expat

ROOT = Path(__file__).resolve().parents[2]

PROJECT_NAME = "ChronoTarot.xcodeproj"
SCHEME_NAME = "ChronoTarot Watch App"
CONTAINER_SCHEME_NAME = "ChronoTarot"
ARCHIVE_CONFIGURATION = "Release"
CONFIG_DIR = Path("Config")
IDENTITY_CONFIG = CONFIG_DIR / "Identity.xcconfig"
PROJECT_CONFIG = CONFIG_DIR / "Project.xcconfig"
COMPILER_CONFIG = CONFIG_DIR / "Compiler.xcconfig"
BUNDLE_ID_SETTING = "CHRONOTAROT_BUNDLE_ID"
APP_GROUP_SETTING = "CHRONOTAROT_APP_GROUP"
# The Swift file that names the App Group, relative to the directory above the
# App directory: the repository root, or a self-test's scratch copy of it.
GROUP_SOURCE = Path("Packages/ChronoTarotKit/Sources/Journal/JournalLocation.swift")
# The watch app's icon set, relative to the App directory.
ICON_SET = Path("ChronoTarot Watch App/Assets.xcassets/AppIcon.appiconset")
ICON_PIXELS = 1024
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
PNG_RGB = 2
CONTAINER_BUNDLE_ID = f"$({BUNDLE_ID_SETTING})"
WATCH_BUNDLE_ID = f"$({BUNDLE_ID_SETTING}).watchkitapp"

WATCH_APP_TYPE = "com.apple.product-type.application"
CONTAINER_TYPE = "com.apple.product-type.application.watchapp2-container"
UI_TEST_TYPE = "com.apple.product-type.bundle.ui-testing"
WIDGETS_TYPE = "com.apple.product-type.app-extension"
UNIT_TEST_TYPE = "com.apple.product-type.bundle.unit-test"
EXPECTED_TARGET_COUNT = 6
WIDGETS_BUNDLE_ID = f"$({BUNDLE_ID_SETTING}).watchkitapp.widgets"
WIDGETS_PRODUCT = "Widgets"
WIDGET_EXTENSION_POINT = "com.apple.widgetkit-extension"
# The copy-files destination Xcode calls "PlugIns and Foundation Extensions".
PLUGINS_SPEC = "13"
APP_GROUPS_ENTITLEMENT = "com.apple.security.application-groups"
APP_GROUP_REFERENCE = f"$({APP_GROUP_SETTING})"

WATCH_DEPLOYMENT_TARGET = "26.0"
WATCH_CONTENT_PATH = "$(CONTENTS_FOLDER_PATH)/Watch"
PRODUCTS_DIRECTORY_SPEC = "16"
PACKAGE_PATH = "../Packages/ChronoTarotKit"
PACKAGE_TESTS = ROOT / "Packages" / "ChronoTarotKit" / "Tests"
UI_TESTS_NAME = "ChronoTarotUITests"
PACKAGE_PRODUCT = "AppShell"
# The StoreKit tests, their scheme, and the watch app that hosts them (docs/adr/0036).
STORE_TESTS_NAME = "StoreKitTests"
STORE_HOST_NAME = "StoreTestHost"
STORE_HOST_BUNDLE_ID = f"$({BUNDLE_ID_SETTING}).storetests"
STORE_TEST_HOST = f"$(BUILT_PRODUCTS_DIR)/{STORE_HOST_NAME}.app/{STORE_HOST_NAME}"
# The products StoreKit's test store sells, relative to the App directory.
STORE_PRODUCTS = "Products.storekit"
# Where deck packs are, relative to the directory above the App directory.
PACK_DIRECTORIES = ("Decks", "DevelopmentDecks")
# The one Swift flag the project passes, to the StoreKit tests alone. Apple's
# SKTestTransaction.h uses a type Apple has deprecated, which is an error under
# QE-2. This makes Apple's folder a system one, whose headers are not warned
# about; it changes nothing for our own code (docs/adr/0036).
STORE_SWIFT_FLAGS = "-Fsystem $(SDKROOT)/Developer/Library/Frameworks"
MAX_OBJECT_VERSION = 77
MAX_FILE_BYTES = 250 * 1024

# The strict compiler settings and their required values (docs/SPEC.md 12.2).
STRICT_SETTINGS = {
    "SWIFT_VERSION": "6",
    "SWIFT_TREAT_WARNINGS_AS_ERRORS": "YES",
    "GCC_TREAT_WARNINGS_AS_ERRORS": "YES",
    "SWIFT_UPCOMING_FEATURE_EXISTENTIAL_ANY": "YES",
    "SWIFT_UPCOMING_FEATURE_INTERNAL_IMPORTS_BY_DEFAULT": "YES",
    "SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY": "YES",
}
# Settings that could quietly undo the strict ones, so no file may set them:
# OTHER_SWIFT_FLAGS = -swift-version 5, for example. ASSETCATALOG_WARNINGS = NO
# silences actool, whose warnings fail scripts/strict-build.sh (QE-2), and
# GCC_WARN_INHIBIT_ALL_WARNINGS silences C.
UNDOING_SETTINGS = (
    "OTHER_SWIFT_FLAGS",
    "SWIFT_SUPPRESS_WARNINGS",
    "SWIFT_WARNINGS_AS_WARNINGS_GROUPS",
    "ASSETCATALOG_WARNINGS",
    "GCC_WARN_INHIBIT_ALL_WARNINGS",
)

BUNDLE_ID_PATTERN = re.compile(r"^[A-Za-z][A-Za-z0-9-]*(\.[A-Za-z][A-Za-z0-9-]*)+$")

type PlistValue = str | list[PlistValue] | dict[str, PlistValue]
type PlistDict = dict[str, PlistValue]


class ProjectError(Exception):
    """The project file could not be read."""


# --- Reading the OpenStep property list that project.pbxproj is written in ------

_LEXEME = re.compile(
    r"""
    (?P<space>\s+|/\*.*?\*/|//[^\n]*)
    | (?P<quoted>"(?:[^"\\]|\\.)*")
    | (?P<bare>[A-Za-z0-9_$/:.\-+<>]+)
    | (?P<punct>[{}();=,])
    """,
    re.VERBOSE | re.DOTALL,
)


def _lexemes(text: str) -> list[str]:
    """Split OpenStep plist text into strings and punctuation, without comments."""
    lexemes: list[str] = []
    position = 0
    while position < len(text):
        match = _LEXEME.match(text, position)
        if match is None:
            message = f"unexpected character {text[position]!r} at offset {position}"
            raise ProjectError(message)
        position = match.end()
        if match["quoted"] is not None:
            lexemes.append("\0" + match["quoted"][1:-1].replace('\\"', '"').replace("\\\\", "\\"))
        elif match["bare"] is not None:
            lexemes.append("\0" + match["bare"])
        elif match["punct"] is not None:
            lexemes.append(match["punct"])
    return lexemes


class _Parser:
    """Recursive-descent parser over the lexeme list. Strings carry a NUL prefix."""

    def __init__(self, lexemes: list[str]) -> None:
        self._lexemes = lexemes
        self._index = 0

    def _next(self) -> str:
        if self._index >= len(self._lexemes):
            message = "unexpected end of file"
            raise ProjectError(message)
        lexeme = self._lexemes[self._index]
        self._index += 1
        return lexeme

    def _expect(self, punct: str) -> None:
        lexeme = self._next()
        if lexeme != punct:
            message = f"expected {punct!r}, found {lexeme.lstrip(chr(0))!r}"
            raise ProjectError(message)

    def _peek(self) -> str:
        if self._index >= len(self._lexemes):
            message = "unexpected end of file"
            raise ProjectError(message)
        return self._lexemes[self._index]

    def value(self) -> PlistValue:
        lexeme = self._next()
        if lexeme == "{":
            return self._dict()
        if lexeme == "(":
            return self._array()
        if lexeme.startswith("\0"):
            return lexeme[1:]
        message = f"unexpected {lexeme!r}"
        raise ProjectError(message)

    def _dict(self) -> PlistDict:
        result: PlistDict = {}
        while self._peek() != "}":
            key = self.value()
            if not isinstance(key, str):
                message = "a dictionary key must be a string"
                raise ProjectError(message)
            self._expect("=")
            result[key] = self.value()
            self._expect(";")
        self._next()
        return result

    def _array(self) -> list[PlistValue]:
        result: list[PlistValue] = []
        while self._peek() != ")":
            result.append(self.value())
            if self._peek() == ",":
                self._next()
        self._next()
        return result

    def finish(self) -> None:
        if self._index != len(self._lexemes):
            message = "text after the end of the property list"
            raise ProjectError(message)


def parse_openstep(text: str) -> PlistDict:
    """Parse an OpenStep-format property list into dictionaries, lists and strings.

    Raises:
        ProjectError: the text is not a well-formed OpenStep property list.
    """
    parser = _Parser(_lexemes(text))
    root = parser.value()
    parser.finish()
    if not isinstance(root, dict):
        message = "the top level is not a dictionary"
        raise ProjectError(message)
    return root


# --- A view of the project ---------------------------------------------------------


def _as_dict(value: PlistValue | None) -> PlistDict:
    return value if isinstance(value, dict) else {}


def _as_list(value: PlistValue | None) -> list[PlistValue]:
    return value if isinstance(value, list) else []


def _as_str(value: PlistValue | None) -> str:
    return value if isinstance(value, str) else ""


@dataclass(frozen=True)
class Project:
    """The parsed project file, with lookups by object ID."""

    root: PlistDict

    @property
    def objects(self) -> PlistDict:
        """Every object in the file, keyed by its ID."""
        return _as_dict(self.root.get("objects"))

    def obj(self, object_id: PlistValue | None) -> PlistDict:
        """Return the object with this ID, or an empty dictionary."""
        return _as_dict(self.objects.get(_as_str(object_id)))

    def of_isa(self, isa: str) -> dict[str, PlistDict]:
        """Return every object of one class, keyed by ID."""
        return {
            key: value for key, value in self.objects.items() if isinstance(value, dict) and value.get("isa") == isa
        }

    def project_object(self) -> PlistDict:
        """Return the PBXProject object."""
        return self.obj(self.root.get("rootObject"))

    def configurations(self, owner: PlistDict) -> list[PlistDict]:
        """Return the build configurations of a target or of the project."""
        config_list = self.obj(owner.get("buildConfigurationList"))
        return [self.obj(item) for item in _as_list(config_list.get("buildConfigurations"))]

    def phases(self, target: PlistDict, isa: str) -> list[PlistDict]:
        """Return a target's build phases of one class."""
        found = [self.obj(item) for item in _as_list(target.get("buildPhases"))]
        return [phase for phase in found if phase.get("isa") == isa]


def _settings(config: PlistDict) -> PlistDict:
    return _as_dict(config.get("buildSettings"))


def _setting_everywhere(project: Project, target: PlistDict, key: str, expected: str) -> list[str]:
    """Fail unless every configuration of the target sets ``key`` to ``expected``."""
    failures: list[str] = []
    name = _as_str(target.get("name"))
    configs = project.configurations(target)
    if not configs:
        failures.append(f"target {name!r} has no build configurations")
    for config in configs:
        actual = _as_str(_settings(config).get(key))
        if actual != expected:
            config_name = _as_str(config.get("name"))
            failures.append(f"target {name!r} ({config_name}): {key} is {actual!r}, expected {expected!r}")
    return failures


# --- Reading the xcconfig files -------------------------------------------------------

_XCCONFIG_INCLUDE = re.compile(r'^\s*#include\??\s+"(?P<path>[^"]+)"\s*$')
_XCCONFIG_SETTING = re.compile(
    r"^\s*(?P<key>[A-Za-z_][A-Za-z0-9_]*)(?P<condition>\[[^\]]*\])?\s*=\s*(?P<value>.*?)\s*;?\s*$",
)


@dataclass(frozen=True)
class XcconfigSetting:
    """One assignment in an xcconfig file."""

    key: str
    condition: str
    value: str
    source: str


def read_xcconfig(path: Path, seen: frozenset[Path] = frozenset()) -> list[XcconfigSetting]:
    """Return every assignment in an xcconfig file and the files it includes, in order.

    Raises:
        ProjectError: a file is missing, or includes itself.
    """
    resolved = path.resolve()
    if resolved in seen:
        message = f"{path.name} includes itself"
        raise ProjectError(message)
    if not path.is_file():
        message = f"{path} not found"
        raise ProjectError(message)
    settings: list[XcconfigSetting] = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if (include := _XCCONFIG_INCLUDE.match(line)) is not None:
            settings += read_xcconfig(path.parent / include["path"], seen | {resolved})
        elif (setting := _XCCONFIG_SETTING.match(line.split("//", 1)[0])) is not None:
            condition = setting["condition"] or ""
            settings.append(XcconfigSetting(setting["key"], condition, setting["value"], path.name))
    return settings


# --- The checks -----------------------------------------------------------------------


@dataclass(frozen=True)
class Targets:
    """The six targets, found by product type, and the two watch apps by name."""

    watch: tuple[str, PlistDict]
    container: tuple[str, PlistDict]
    ui_tests: tuple[str, PlistDict]
    widgets: tuple[str, PlistDict]
    store_tests: tuple[str, PlistDict]
    store_host: tuple[str, PlistDict]


def find_targets(project: Project) -> tuple[Targets | None, list[str]]:
    """Find the six targets by product type, or explain why they are not there.

    The StoreKit tests' host is a watch app too, so it is told apart by name.
    """
    targets = project.of_isa("PBXNativeTarget")
    failures: list[str] = []
    if len(targets) != EXPECTED_TARGET_COUNT:
        names = sorted(_as_str(target.get("name")) for target in targets.values())
        failures.append(f"expected exactly {EXPECTED_TARGET_COUNT} targets, found {len(targets)}: {names}")
    by_type: dict[str, list[tuple[str, PlistDict]]] = {}
    hosts: list[tuple[str, PlistDict]] = []
    for key, target in targets.items():
        product_type = _as_str(target.get("productType"))
        if product_type == WATCH_APP_TYPE and target.get("name") == STORE_HOST_NAME:
            hosts.append((key, target))
        else:
            by_type.setdefault(product_type, []).append((key, target))
    if len(hosts) != 1:
        failures.append(f"expected one watch app called {STORE_HOST_NAME!r}, found {len(hosts)}")
    found: dict[str, tuple[str, PlistDict]] = {}
    for product_type in (WATCH_APP_TYPE, CONTAINER_TYPE, UI_TEST_TYPE, WIDGETS_TYPE, UNIT_TEST_TYPE):
        matches = by_type.get(product_type, [])
        if len(matches) != 1:
            failures.append(f"expected one target of type {product_type}, found {len(matches)}")
        else:
            found[product_type] = matches[0]
    if failures:
        return None, failures
    return Targets(
        watch=found[WATCH_APP_TYPE],
        container=found[CONTAINER_TYPE],
        ui_tests=found[UI_TEST_TYPE],
        widgets=found[WIDGETS_TYPE],
        store_tests=found[UNIT_TEST_TYPE],
        store_host=hosts[0],
    ), []


def _read_plist(path: Path) -> tuple[dict[str, object] | None, str | None]:
    """A property list as a dictionary; or why it cannot be read."""
    try:
        with path.open("rb") as stream:
            values = plistlib.load(stream)
    except (OSError, plistlib.InvalidFileException, ValueError) as error:
        return None, f"cannot read {path.name}: {error}"
    if not isinstance(values, dict):
        return None, f"{path.name} is not a dictionary"
    return values, None


def _setting_files(project: Project, target: PlistDict, key: str) -> tuple[str | None, list[str]]:
    """The one file every configuration of a target names in ``key``; or why there is not one."""
    name = _as_str(target.get("name"))
    values = {_as_str(_settings(config).get(key)) for config in project.configurations(target)}
    if len(values) != 1 or "" in values:
        return None, [f"target {name!r} must set {key} to one file in every configuration, found {sorted(values)}"]
    return values.pop(), []


def check_widgets(project: Project, targets: Targets, app_dir: Path) -> list[str]:
    """The widget extension: watchOS 26.0, its bundle ID, only Widgets linked, its extension point, embedded."""
    _, widgets = targets.widgets
    failures: list[str] = []
    failures += _setting_everywhere(project, widgets, "SDKROOT", "watchos")
    failures += _setting_everywhere(project, widgets, "WATCHOS_DEPLOYMENT_TARGET", WATCH_DEPLOYMENT_TARGET)
    failures += _setting_everywhere(project, widgets, "PRODUCT_BUNDLE_IDENTIFIER", WIDGETS_BUNDLE_ID)

    products = sorted(
        _as_str(project.obj(item).get("productName")) for item in _as_list(widgets.get("packageProductDependencies"))
    )
    if products != [WIDGETS_PRODUCT]:
        failures.append(
            f"the widget extension links the package products {products}; it may link only {WIDGETS_PRODUCT!r}, "
            "never AppShell (docs/adr/0028)",
        )
    linked = [
        project.obj(item)
        for phase in project.phases(widgets, "PBXFrameworksBuildPhase")
        for item in _as_list(phase.get("files"))
    ]
    frameworks = sorted(
        _as_str(project.obj(item.get("fileRef")).get("path")) or _as_str(item.get("fileRef"))
        for item in linked
        if item.get("productRef") is None
    )
    if frameworks:
        failures.append(
            f"the widget extension links {frameworks}; it may link only the package product {WIDGETS_PRODUCT!r}, "
            "so nothing that could reach the network (non-negotiable 2)",
        )

    info, info_failures = _setting_files(project, widgets, "INFOPLIST_FILE")
    failures += info_failures
    if info is not None:
        values, problem = _read_plist(app_dir / info)
        if values is None:
            failures.append(f"the widget extension's Info.plist: {problem}")
        else:
            extension = values.get("NSExtension")
            point = extension.get("NSExtensionPointIdentifier") if isinstance(extension, dict) else None
            if point != WIDGET_EXTENSION_POINT:
                failures.append(
                    f"the widget extension's NSExtensionPointIdentifier is {point!r}, expected "
                    f"{WIDGET_EXTENSION_POINT!r}",
                )

    widgets_product = _as_str(widgets.get("productReference"))
    embedded = [
        _as_str(project.obj(item).get("fileRef"))
        for phase in project.phases(targets.watch[1], "PBXCopyFilesBuildPhase")
        if phase.get("dstSubfolderSpec") == PLUGINS_SPEC
        for item in _as_list(phase.get("files"))
    ]
    if widgets_product not in embedded:
        failures.append("the watch app does not embed the widget extension in PlugIns (docs/adr/0028)")
    return failures


def check_app_group_entitlements(project: Project, targets: Targets, app_dir: Path) -> list[str]:
    """The watch app and the widget extension each name the one App Group, from Identity.xcconfig."""
    failures: list[str] = []
    for _, target in (targets.watch, targets.widgets):
        name = _as_str(target.get("name"))
        path, path_failures = _setting_files(project, target, "CODE_SIGN_ENTITLEMENTS")
        failures += path_failures
        if path is None:
            continue
        values, problem = _read_plist(app_dir / path)
        if values is None:
            failures.append(f"target {name!r}'s entitlements: {problem}")
            continue
        groups = values.get(APP_GROUPS_ENTITLEMENT)
        if groups != [APP_GROUP_REFERENCE]:
            failures.append(
                f"target {name!r}'s entitlements name the App Groups {groups!r}, expected [{APP_GROUP_REFERENCE!r}]; "
                "the watch app and the widget share one group (docs/adr/0024)",
            )
    return failures


def check_watch_app(project: Project, targets: Targets) -> list[str]:
    """The watch app: watchOS, watch-only, 26.0, its bundle ID, and AppShell linked."""
    _, watch = targets.watch
    failures: list[str] = []
    failures += _setting_everywhere(project, watch, "SDKROOT", "watchos")
    failures += _setting_everywhere(project, watch, "WATCHOS_DEPLOYMENT_TARGET", WATCH_DEPLOYMENT_TARGET)
    failures += _setting_everywhere(project, watch, "INFOPLIST_KEY_WKWatchOnly", "YES")
    failures += _setting_everywhere(project, watch, "PRODUCT_BUNDLE_IDENTIFIER", WATCH_BUNDLE_ID)

    products = [project.obj(item) for item in _as_list(watch.get("packageProductDependencies"))]
    linked = [product for product in products if product.get("productName") == PACKAGE_PRODUCT]
    if not linked:
        failures.append(f"the watch app does not link the package product {PACKAGE_PRODUCT}")
    package_paths = [
        _as_str(project.obj(reference).get("relativePath"))
        for reference in _as_list(project.project_object().get("packageReferences"))
        if project.obj(reference).get("isa") == "XCLocalSwiftPackageReference"
    ]
    if package_paths != [PACKAGE_PATH]:
        failures.append(f"expected one local package at {PACKAGE_PATH!r}, found {package_paths}")
    return failures


def check_container(project: Project, targets: Targets) -> list[str]:
    """The container: no sources, its bundle ID, and the watch app embedded."""
    _, container = targets.container
    failures = _setting_everywhere(project, container, "PRODUCT_BUNDLE_IDENTIFIER", CONTAINER_BUNDLE_ID)

    source_files = [
        item for phase in project.phases(container, "PBXSourcesBuildPhase") for item in _as_list(phase.get("files"))
    ]
    if source_files or _as_list(container.get("fileSystemSynchronizedGroups")):
        failures.append("the iOS container has sources; it must hold no code (REL-9)")

    watch_product = _as_str(targets.watch[1].get("productReference"))
    embeds = [
        phase
        for phase in project.phases(container, "PBXCopyFilesBuildPhase")
        if phase.get("dstPath") == WATCH_CONTENT_PATH and phase.get("dstSubfolderSpec") == PRODUCTS_DIRECTORY_SPEC
    ]
    embedded = [_as_str(project.obj(item).get("fileRef")) for phase in embeds for item in _as_list(phase.get("files"))]
    if watch_product not in embedded:
        failures.append(f"the iOS container does not embed the watch app in {WATCH_CONTENT_PATH}")
    if any(reference != watch_product for reference in embedded):
        failures.append(f"the iOS container copies something besides the watch app into {WATCH_CONTENT_PATH}")
    return failures + check_container_phases(project, container, embeds)


def check_container_phases(project: Project, container: PlistDict, embeds: list[PlistDict]) -> list[str]:
    """The container has no build phase but its empty Sources phase and one watch-app embed.

    A Resources phase, a Run Script phase, a Frameworks phase or a second copy
    phase would each put something into the container that is not the watch
    app, or run code while building it (REL-9).
    """
    failures: list[str] = []
    embed = embeds[0] if embeds else None
    for item in _as_list(container.get("buildPhases")):
        phase = project.obj(item)
        isa = _as_str(phase.get("isa"))
        if isa == "PBXSourcesBuildPhase" or phase is embed:
            continue
        name = _as_str(phase.get("name")) or isa
        failures.append(
            f"the iOS container has a {isa} ({name!r}); its only build phase may be the one that embeds the "
            "watch app (REL-9)",
        )
    return failures


def check_store_targets(project: Project, targets: Targets) -> list[str]:
    """The StoreKit tests run in their own host, and nothing of theirs is in any other target (docs/adr/0036)."""
    tests_id, tests = targets.store_tests
    host_id, host = targets.store_host
    failures: list[str] = []
    for target in (tests, host):
        failures += _setting_everywhere(project, target, "SDKROOT", "watchos")
        failures += _setting_everywhere(project, target, "WATCHOS_DEPLOYMENT_TARGET", WATCH_DEPLOYMENT_TARGET)
        failures += _setting_everywhere(project, target, "SKIP_INSTALL", "YES")
    failures += _setting_everywhere(project, host, "PRODUCT_BUNDLE_IDENTIFIER", STORE_HOST_BUNDLE_ID)
    failures += _setting_everywhere(project, tests, "TEST_HOST", STORE_TEST_HOST)

    theirs = {_as_str(tests.get("productReference")), _as_str(host.get("productReference"))}
    theirs |= {key for key, file in project.of_isa("PBXFileReference").items() if file.get("path") == STORE_PRODUCTS}
    for key, target in project.of_isa("PBXNativeTarget").items():
        if key in {tests_id, host_id}:
            continue
        name = _as_str(target.get("name"))
        held = [
            _as_str(project.obj(item).get("fileRef"))
            for phase in _as_list(target.get("buildPhases"))
            for item in _as_list(project.obj(phase).get("files"))
        ]
        failures += [
            f"target {name!r} holds {_as_str(project.obj(reference).get('path'))}; it is for the StoreKit tests alone "
            "(docs/adr/0036)"
            for reference in held
            if reference in theirs
        ]
        needed = [_as_str(project.obj(item).get("target")) for item in _as_list(target.get("dependencies"))]
        failures += [
            f"target {name!r} depends on {_as_str(project.obj(other).get('name'))!r}; it is for the StoreKit tests "
            "alone (docs/adr/0036)"
            for other in needed
            if other in {tests_id, host_id}
        ]
    return failures


def check_project_level(project: Project, base: Path) -> list[str]:
    """Format version, and every project configuration based on Project.xcconfig."""
    failures: list[str] = []
    version = _as_str(project.root.get("objectVersion"))
    if not version.isdigit() or int(version) > MAX_OBJECT_VERSION:
        failures.append(f"objectVersion is {version!r}; Xcode 16 and later read at most {MAX_OBJECT_VERSION}")

    configs = project.configurations(project.project_object())
    based = [_as_str(project.obj(config.get("baseConfigurationReference")).get("path")) for config in configs]
    if not configs or any(Path(path).name != base.name for path in based):
        failures.append(f"every project configuration must be based on {base.name}, found {based}")
    return failures


def check_xcconfig_settings(base: Path) -> list[str]:
    """The xcconfig files set every strict setting, plainly, and nothing that could undo them."""
    try:
        settings = read_xcconfig(base)
    except ProjectError as error:
        return [f"cannot read the xcconfig files: {error}"]
    failures: list[str] = []
    effective = {setting.key: setting.value for setting in settings if not setting.condition}
    if BUNDLE_ID_SETTING not in effective:
        failures.append(f"{base.name} does not bring in {BUNDLE_ID_SETTING} from {IDENTITY_CONFIG.name}")
    failures += [
        f"the xcconfig files set {key} to {effective.get(key)!r}, expected {expected!r} (docs/SPEC.md 12.2)"
        for key, expected in STRICT_SETTINGS.items()
        if effective.get(key) != expected
    ]
    failures += [
        f"{setting.source} sets {setting.key}{setting.condition}; set only the plain {setting.key}"
        for setting in settings
        if setting.condition and setting.key in STRICT_SETTINGS
    ]
    failures += [
        f"{setting.source} sets {setting.key}, which could undo the strict compiler settings"
        for setting in settings
        if setting.key in UNDOING_SETTINGS
    ]
    return failures


def _where_it_belongs(key: str) -> str:
    """Where a guarded setting found in the project file should go instead.

    A strict setting belongs in Compiler.xcconfig; an undoing setting is
    refused there too, so it may not be set anywhere.
    """
    if key.split("[", 1)[0] in UNDOING_SETTINGS:
        return "it could undo the strict compiler settings, so it may not be set anywhere"
    return f"it belongs in App/{COMPILER_CONFIG}"


def check_project_file_settings(project: Project, base: Path) -> list[str]:
    """The project file sets none of the strict settings, and no target has an xcconfig of its own (QE-4).

    In Xcode a setting in the project file wins over the xcconfig its
    configuration is based on, and a target's own xcconfig wins over the
    project's, so the check refuses both. The StoreKit tests' one flag is the
    exception, by its exact value (docs/adr/0036).
    """
    guarded = {*STRICT_SETTINGS, *UNDOING_SETTINGS}
    owners = [("the project", project.project_object(), True)]
    owners += [
        (f"target {_as_str(target.get('name'))!r}", target, False)
        for target in project.of_isa("PBXNativeTarget").values()
    ]
    failures: list[str] = []
    for owner_name, owner, is_project in owners:
        is_store_tests = owner.get("productType") == UNIT_TEST_TYPE and owner.get("name") == STORE_TESTS_NAME
        for config in project.configurations(owner):
            config_name = _as_str(config.get("name"))
            for key, value in _settings(config).items():
                if key.split("[", 1)[0] not in guarded:
                    continue
                if not (is_store_tests and key == "OTHER_SWIFT_FLAGS"):
                    failures.append(
                        f"{owner_name} ({config_name}) sets {key} in the project file; {_where_it_belongs(key)} (QE-4)",
                    )
                elif value != STORE_SWIFT_FLAGS:
                    failures.append(
                        f"{owner_name} ({config_name}) sets {key} to {value!r}; it may be {STORE_SWIFT_FLAGS!r} "
                        "and nothing else (docs/adr/0036)",
                    )
            if not is_project and config.get("baseConfigurationReference") is not None:
                failures.append(f"{owner_name} ({config_name}) has an xcconfig of its own; use {base.name}")
    return failures


def check_identity(identity: Path) -> list[str]:
    """The one place the bundle identifier is set."""
    if not identity.is_file():
        return [f"{identity} not found"]
    pattern = re.compile(rf"^\s*{BUNDLE_ID_SETTING}\s*=\s*(?P<value>\S+)\s*$", re.MULTILINE)
    values = [match["value"] for match in pattern.finditer(identity.read_text(encoding="utf-8"))]
    if len(values) != 1:
        return [f"{identity} must set {BUNDLE_ID_SETTING} exactly once, found {len(values)}"]
    if not BUNDLE_ID_PATTERN.match(values[0]):
        return [f"{BUNDLE_ID_SETTING} = {values[0]!r} is not a reverse-DNS bundle identifier"]
    return []


_SETTING_REFERENCE = re.compile(r"\$[({](?P<name>[A-Za-z_][A-Za-z0-9_]*)[)}]")
_SWIFT_ACCESS = r"(?:(?:private|fileprivate|internal|public)\s+)?"
_SWIFT_APP_GROUP = re.compile(
    rf'^\s*{_SWIFT_ACCESS}static\s+let\s+appGroup\s*=\s*"(?P<value>[^"]*)"',
    re.MULTILINE,
)


def expand(value: str, settings: dict[str, str], depth: int = 0) -> str | None:
    """Expand every ``$(NAME)`` in ``value`` from ``settings``; None if one is not set."""
    if depth > len(settings):
        return None
    missing = False

    def lookup(reference: re.Match[str]) -> str:
        nonlocal missing
        found = settings.get(reference["name"])
        if found is None:
            missing = True
            return ""
        return found

    expanded = _SETTING_REFERENCE.sub(lookup, value)
    if missing:
        return None
    return expanded if expanded == value else expand(expanded, settings, depth + 1)


def entitlement_app_group(identity: Path) -> tuple[str | None, list[str]]:
    """The App Group the entitlement names, expanded; or the reasons it cannot be read."""
    try:
        assignments = read_xcconfig(identity)
    except ProjectError as error:
        return None, [str(error)]
    settings = {setting.key: setting.value for setting in assignments if not setting.condition}
    if APP_GROUP_SETTING not in settings:
        return None, [f"{identity.name} does not set {APP_GROUP_SETTING}"]
    group = expand(settings[APP_GROUP_SETTING], settings)
    if group is None:
        return None, [f"{APP_GROUP_SETTING} = {settings[APP_GROUP_SETTING]!r} names a setting that is not set"]
    return group, []


def code_app_group(group_source: Path) -> tuple[str | None, list[str]]:
    """The App Group the app's code opens; or the reasons it cannot be read."""
    if not group_source.is_file():
        return None, [f"{group_source} not found"]
    named = [match["value"] for match in _SWIFT_APP_GROUP.finditer(group_source.read_text(encoding="utf-8"))]
    if len(named) != 1:
        return None, [f"{group_source.name} must name appGroup exactly once, found {len(named)}"]
    return named[0], []


def check_app_group(identity: Path, group_source: Path) -> list[str]:
    """The App Group the entitlement names is the one the app's code opens."""
    entitled, entitlement_failures = entitlement_app_group(identity)
    opened, code_failures = code_app_group(group_source)
    if entitled is None or opened is None:
        return entitlement_failures + code_failures
    if opened != entitled:
        return [
            (
                f"the App Group drifted: {group_source.name} opens {opened!r}, "
                f"but the entitlement's {APP_GROUP_SETTING} is {entitled!r}"
            ),
        ]
    return []


def buildable_references(scheme: Path) -> set[tuple[str | None, str | None]]:
    """Return (BlueprintIdentifier, BlueprintName) for each BuildableReference in a scheme.

    Expat neither fetches external entities nor expands entities recursively
    when nothing asks it to, and a scheme has no DTD.

    Raises:
        expat.ExpatError: the scheme is not well-formed XML.
    """
    found: set[tuple[str | None, str | None]] = set()

    def start(name: str, attributes: dict[str, str]) -> None:
        if name == "BuildableReference":
            found.add((attributes.get("BlueprintIdentifier"), attributes.get("BlueprintName")))

    parser = expat.ParserCreate()
    parser.StartElementHandler = start
    with scheme.open("rb") as stream:
        parser.ParseFile(stream)
    return found


def check_scheme(scheme: Path, targets: Targets) -> list[str]:
    """The shared watch scheme exists, builds the watch app, and never names the container."""
    if not scheme.is_file():
        return [f"shared scheme {scheme.name!r} not found"]
    try:
        named = buildable_references(scheme)
    except expat.ExpatError as error:
        return [f"{scheme.name} is not valid XML: {error}"]
    container_id, container = targets.container
    watch_id, _ = targets.watch
    failures: list[str] = []
    if any(ident == container_id or name == container.get("name") for ident, name in named):
        failures.append(f"the scheme {SCHEME_NAME!r} names the iOS container; it must never build it (REL-11)")
    if watch_id not in {ident for ident, _ in named}:
        failures.append(f"the scheme {SCHEME_NAME!r} does not build the watch app")
    return failures


def testables(scheme: Path) -> set[str]:
    """Return the BlueprintName of each test target the scheme's test action runs, the skipped ones left out.

    Raises:
        expat.ExpatError: the scheme is not well-formed XML.
    """
    found: set[str] = set()
    # Whether the TestableReference being read is skipped; empty outside one.
    current: list[bool] = []

    def start(name: str, attributes: dict[str, str]) -> None:
        if name == "TestableReference":
            current.append(attributes.get("skipped") == "YES")
        elif name == "BuildableReference" and current and not current[-1]:
            found.add(attributes.get("BlueprintName", ""))

    def end(name: str) -> None:
        if name == "TestableReference":
            current.pop()

    parser = expat.ParserCreate()
    parser.StartElementHandler = start
    parser.EndElementHandler = end
    with scheme.open("rb") as stream:
        parser.ParseFile(stream)
    return found


def check_scheme_tests(scheme: Path, package_tests: Path) -> list[str]:
    """The watch scheme's test action runs the UI tests and every one of the package's test targets."""
    if not scheme.is_file():
        return []  # check_scheme reports the missing scheme.
    try:
        tested = testables(scheme)
    except expat.ExpatError:
        return []  # check_scheme reports the malformed scheme.
    wanted = [UI_TESTS_NAME, *sorted(path.name for path in package_tests.iterdir() if path.is_dir())]
    return [
        f"the scheme {SCHEME_NAME!r} does not run {name}; add it to the scheme's test targets in App/project.yml"
        for name in wanted
        if name not in tested
    ]


def build_action_entries(scheme: Path) -> list[tuple[dict[str, str], set[str | None]]]:
    """Return each BuildActionEntry's attributes and the BlueprintIdentifiers it references.

    Raises:
        expat.ExpatError: the scheme is not well-formed XML.
    """
    entries: list[tuple[dict[str, str], set[str | None]]] = []
    # The entry being read, or None outside a BuildActionEntry: the test,
    # launch and profile actions reference targets too, and do not count.
    current: list[set[str | None]] = []

    def start(name: str, attributes: dict[str, str]) -> None:
        if name == "BuildActionEntry":
            references: set[str | None] = set()
            entries.append((dict(attributes), references))
            current.append(references)
        elif name == "BuildableReference" and current:
            current[-1].add(attributes.get("BlueprintIdentifier"))

    def end(name: str) -> None:
        if name == "BuildActionEntry":
            current.pop()

    parser = expat.ParserCreate()
    parser.StartElementHandler = start
    parser.EndElementHandler = end
    with scheme.open("rb") as stream:
        parser.ParseFile(stream)
    return entries


def archive_configuration(scheme: Path) -> str | None:
    """Return the configuration the scheme's Archive action builds, or None if it names none.

    Raises:
        expat.ExpatError: the scheme is not well-formed XML.
    """
    found: list[str | None] = []

    def start(name: str, attributes: dict[str, str]) -> None:
        if name == "ArchiveAction":
            found.append(attributes.get("buildConfiguration"))

    parser = expat.ParserCreate()
    parser.StartElementHandler = start
    with scheme.open("rb") as stream:
        parser.ParseFile(stream)
    return found[0] if found else None


def check_container_scheme(scheme: Path, targets: Targets) -> list[str]:
    """The shared container scheme archives the container and never builds it for testing or running."""
    if not scheme.is_file():
        return [f"shared scheme {scheme.name!r} not found; scripts/archive-guard.sh archives it"]
    try:
        entries = build_action_entries(scheme)
    except expat.ExpatError as error:
        return [f"{scheme.name} is not valid XML: {error}"]
    container_id, _ = targets.container
    container_entries = [attributes for attributes, references in entries if container_id in references]
    failures: list[str] = []
    if not any(attributes.get("buildForArchiving") == "YES" for attributes in container_entries):
        failures.append(f"the scheme {CONTAINER_SCHEME_NAME!r} does not archive the iOS container")
    failures += [
        f"the scheme {CONTAINER_SCHEME_NAME!r} builds the iOS container for {action.lower()}; "
        "it may only archive it (REL-11)"
        for action in ("Testing", "Running")
        if any(attributes.get(f"buildFor{action}") == "YES" for attributes in container_entries)
    ]
    configuration = archive_configuration(scheme)
    if configuration != ARCHIVE_CONFIGURATION:
        failures.append(
            f"the scheme {CONTAINER_SCHEME_NAME!r} archives in {configuration!r}, expected "
            f"{ARCHIVE_CONFIGURATION!r}; scripts/archive-guard.sh archives what the scheme archives (#100)",
        )
    return failures


def check_store_scheme(scheme: Path, targets: Targets) -> list[str]:
    """The StoreKit tests' scheme builds them and their host, for testing alone, and runs the tests."""
    if not scheme.is_file():
        return [f"shared scheme {scheme.name!r} not found; scripts/watch-sim.sh store-tests runs it"]
    try:
        named = {ident for ident, _ in buildable_references(scheme)}
        entries = build_action_entries(scheme)
        tested = testables(scheme)
    except expat.ExpatError as error:
        return [f"{scheme.name} is not valid XML: {error}"]
    failures: list[str] = []
    if named != {targets.store_tests[0], targets.store_host[0]}:
        failures.append(
            f"the scheme {STORE_TESTS_NAME!r} names targets besides its own, or not both of them: "
            f"{STORE_TESTS_NAME} and {STORE_HOST_NAME} (docs/adr/0036)",
        )
    if tested != {STORE_TESTS_NAME}:
        failures.append(f"the scheme {STORE_TESTS_NAME!r} runs {sorted(tested)}, expected [{STORE_TESTS_NAME!r}]")
    failures += [
        f"the scheme {STORE_TESTS_NAME!r} builds for {action.lower()}; it may build for testing only (docs/adr/0036)"
        for action in ("Archiving", "Running", "Profiling")
        if any(attributes.get(f"buildFor{action}") == "YES" for attributes, _ in entries)
    ]
    return failures


def check_never_in_scheme(scheme: Path, targets: Targets) -> list[str]:
    """The app's or the container's scheme names neither the StoreKit tests nor their host."""
    if not scheme.is_file():
        return []  # The scheme's own check reports the missing scheme.
    try:
        named = {ident for ident, _ in buildable_references(scheme)}
    except expat.ExpatError:
        return []  # The scheme's own check reports the malformed scheme.
    return [
        f"the scheme {scheme.stem!r} names {_as_str(target.get('name'))!r}; only {STORE_TESTS_NAME!r} may "
        "(docs/adr/0036)"
        for ident, target in (targets.store_tests, targets.store_host)
        if ident in named
    ]


def pack_manifests(root: Path) -> list[Path]:
    """Every deck pack's manifest in the repository at ``root``."""
    return sorted(path for directory in PACK_DIRECTORIES for path in (root / directory).glob("*/deck.json"))


def premium_products(root: Path) -> set[str]:
    """The product identifier of every premium pack in the repository at ``root`` (IAP-1)."""
    found: set[str] = set()
    for manifest in pack_manifests(root):
        access = json.loads(manifest.read_text(encoding="utf-8"))["access"]
        if access["kind"] == "premium":
            found.add(access["productID"])
    return found


def check_store_products(products: Path, root: Path) -> list[str]:
    """StoreKit's test store sells exactly the premium packs' products, as non-consumables (IAP-1, IAP-9)."""
    try:
        sold = {
            product["productID"]: product["type"]
            for product in json.loads(products.read_text(encoding="utf-8"))["products"]
        }
    except (OSError, ValueError, KeyError, TypeError) as error:
        return [f"cannot read {products.name}: {type(error).__name__}: {error}"]
    try:
        wanted = premium_products(root)
    except (OSError, ValueError, KeyError, TypeError) as error:
        return [f"cannot read a pack's deck.json: {type(error).__name__}: {error}"]
    # With nothing to compare, an empty products file would pass.
    if not wanted:
        return [f"no premium pack found to compare {products.name} with, in {' or '.join(PACK_DIRECTORIES)}"]
    failures = [
        f"{products.name} does not sell {product}, which a premium pack names" for product in sorted(wanted - set(sold))
    ]
    failures += [
        f"{products.name} sells {product}, which no premium pack names" for product in sorted(set(sold) - wanted)
    ]
    failures += [
        f"{products.name}: {product} is a {kind!r}, expected 'NonConsumable' (IAP-1)"
        for product, kind in sorted(sold.items())
        if kind != "NonConsumable"
    ]
    return failures


def icon_filenames(icon_set: Path) -> list[str | None]:
    """The file each image of an icon set names, None for an image that names none.

    Raises:
        ValueError: Contents.json is not an icon set's JSON.
    """
    contents = json.loads((icon_set / "Contents.json").read_text(encoding="utf-8"))
    images = contents.get("images") if isinstance(contents, dict) else None
    if not isinstance(images, list) or not all(isinstance(image, dict) for image in images):
        message = "it holds no list of images"
        raise ValueError(message)
    return [image.get("filename") for image in images]


def check_icon_image(image: Path) -> list[str]:
    """The icon is a PNG of the one size watchOS takes, in RGB with no transparency."""
    if not image.is_file():
        return [f"the app icon {image.name} not found"]
    data = image.read_bytes()
    header = struct.Struct(">8s4x4sIIBB")
    if len(data) < header.size:
        return [f"the app icon {image.name} is not a PNG"]
    signature, chunk, width, height, _, color_type = header.unpack_from(data)
    if signature != PNG_SIGNATURE or chunk != b"IHDR":
        return [f"the app icon {image.name} is not a PNG"]
    failures: list[str] = []
    if (width, height) != (ICON_PIXELS, ICON_PIXELS):
        failures.append(f"the app icon is {width} by {height} pixels, expected {ICON_PIXELS} by {ICON_PIXELS}")
    if color_type != PNG_RGB or b"tRNS" in data[: data.find(b"IDAT")]:
        failures.append("the app icon must be an RGB PNG with no transparency")
    return failures


def check_app_icon(icon_set: Path) -> list[str]:
    """The watch app's icon set names one image, and that image can ship (#70)."""
    if not (icon_set / "Contents.json").is_file():
        return [f"{icon_set.name}/Contents.json not found"]
    try:
        names = icon_filenames(icon_set)
    except ValueError as error:
        return [f"{icon_set.name}/Contents.json is not readable: {error}"]
    if len(names) != 1 or not names[0]:
        return [f"{icon_set.name} must name exactly one image file, found {names}"]
    return check_icon_image(icon_set / names[0])


def check_sizes(project_dir: Path) -> list[str]:
    """No file in the project may exceed check-added-large-files' limit."""
    return [
        f"{path.relative_to(project_dir)} is {path.stat().st_size} bytes, over {MAX_FILE_BYTES}"
        for path in sorted(project_dir.rglob("*"))
        if path.is_file() and path.stat().st_size > MAX_FILE_BYTES
    ]


def check(app_dir: Path, package_tests: Path = PACKAGE_TESTS) -> list[str]:
    """Run every check against the project in ``app_dir``; return the failures.

    ``package_tests`` is the package's Tests directory, whose subdirectories are
    the test targets the watch scheme must run. The Swift file that names the
    App Group is read at ``GROUP_SOURCE`` beside ``app_dir``, and the deck packs
    in ``PACK_DIRECTORIES`` beside it.
    """
    project_dir = app_dir / PROJECT_NAME
    pbxproj = project_dir / "project.pbxproj"
    identity = app_dir / IDENTITY_CONFIG
    base = app_dir / PROJECT_CONFIG
    if not pbxproj.is_file():
        return [f"{pbxproj} not found"]
    try:
        project = Project(parse_openstep(pbxproj.read_text(encoding="utf-8")))
    except ProjectError as error:
        return [f"{pbxproj} is not a readable project file: {error}"]

    failures = check_identity(identity) + check_app_group(identity, app_dir.parent / GROUP_SOURCE)
    failures += check_project_level(project, base) + check_sizes(project_dir)
    failures += check_app_icon(app_dir / ICON_SET)
    failures += check_store_products(app_dir / STORE_PRODUCTS, app_dir.parent)
    failures += check_xcconfig_settings(base) + check_project_file_settings(project, base)
    targets, target_failures = find_targets(project)
    failures += target_failures
    if targets is not None:
        failures += check_watch_app(project, targets)
        failures += check_container(project, targets)
        failures += check_widgets(project, targets, app_dir)
        failures += check_app_group_entitlements(project, targets, app_dir)
        failures += check_store_targets(project, targets)
        scheme = project_dir / "xcshareddata" / "xcschemes" / f"{SCHEME_NAME}.xcscheme"
        failures += check_scheme(scheme, targets)
        failures += check_scheme_tests(scheme, package_tests)
        container_scheme = project_dir / "xcshareddata" / "xcschemes" / f"{CONTAINER_SCHEME_NAME}.xcscheme"
        failures += check_container_scheme(container_scheme, targets)
        failures += check_store_scheme(scheme.with_name(f"{STORE_TESTS_NAME}.xcscheme"), targets)
        failures += check_never_in_scheme(scheme, targets) + check_never_in_scheme(container_scheme, targets)
    return failures


def main(argv: list[str] | None = None) -> int:
    """Entry point: print the outcome and return the process exit code."""
    arguments = argparse.ArgumentParser(description=__doc__.splitlines()[0] if __doc__ else None)
    arguments.add_argument("--app-dir", type=Path, default=ROOT / "App", help="directory holding the project")
    options = arguments.parse_args(argv)
    failures = check(options.app_dir)
    if failures:
        print(f"Xcode project check failed ({len(failures)}):", file=sys.stderr)
        for failure in failures:
            print(f"  {failure}", file=sys.stderr)
        return 1
    print(
        "Xcode project check passed: six targets, an empty container, a widget extension the watch app "
        "embeds that links only Widgets, a watch scheme that never builds the container "
        "and tests the UI tests and every package test target, "
        "a container scheme that only archives it, "
        "one App Group in both entitlements and the code, "
        "one opaque app icon, "
        "StoreKit tests and a host that no app target or scheme holds, selling the premium packs' products, "
        "and the strict compiler settings set in the xcconfig files only, but for those tests' one flag.",
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
