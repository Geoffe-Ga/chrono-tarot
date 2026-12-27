# ADR-0015: Encode deck images with pinned Pillow and pillow-heif

| | |
| --- | --- |
| **Status** | Accepted; the owner may reverse it |
| **Date** | 2026-12-03 |
| **Decided by** | The implementer of #21; the licence note is for the owner |

## Context

`scripts/deck build` (TOOL-2) turns scans into HEIC card images and thumbnails (DATA-2). Its tests run in `scripts/check-all.sh`, which CI runs on Linux in the Static checks job and on macOS before every push. Skipped tests are not allowed, so the encoder must work on both, at a version this repository chooses.

## Decision

- **The encoder** is [pillow-heif](https://github.com/bigcat88/pillow_heif), with [Pillow](https://python-pillow.github.io/) for decoding scans, colour management (LittleCMS), cropping and resizing. Both are pinned to exact versions in `requirements-dev.txt` and in the `mypy` hook's `additional_dependencies`. Only `build` imports them, so the `deck-validate` and `deck-budget` hooks do not install them. A test fails if the pins differ, because Dependabot bumps the requirements file but not the hooks.
- **The settings** are fixed in `scripts/deck_tool/build.py`: quality 60, 8-bit 4:2:0, an sRGB NCLX colour tag, no alpha, no EXIF, XMP or ICC data, and x265 run single-threaded (no thread pool, no frame threads, no wavefront parallelism) so the same scans and the same pins give the same bytes.
- **Not tested**: byte-identical output across platforms or library versions. The tests check dimensions, pixels, sizes and the HEIC structure, and that one machine encodes one scan to the same bytes twice.

## Options considered

- **Pillow with pillow-heif (chosen).** Wheels for macOS arm64 and manylinux x86_64 bundle libheif, x265 and libde265, so `pip install` is the whole setup on both systems and the version is exact. Both packages ship type information (`py.typed`), so mypy strict needs no stubs and no suppressions.
- **`sips` or ImageIO on macOS.** Apple's own encoder, but macOS-only, so the Linux gate could not run the tests, and its version is whatever the OS ships, so it cannot be pinned.
- **`heif-enc` from Homebrew or apt.** A command-line encoder from libheif. The package managers ship different versions, neither is pinned by this repository, and the tool would be a second installation step outside `requirements-dev.txt`.
- **AVIF or JPEG instead of HEIC.** DATA-2 fixes HEIC, which the watch decodes in hardware.

## Consequences

- **Licences, for the owner.** The pillow-heif wheels bundle x265, which is GPL-2.0-or-later, and libheif and libde265, which are LGPL-3.0. They run only on a developer's machine and in CI, to make the images. Nothing from them is linked into or shipped with the app: the app contains only the HEIC files they produce, which Apple's ImageIO decodes. The repository's own licence is still undecided (SPEC section 15). No action is needed unless the owner objects to depending on GPL tooling.
- **Verification.** A card built by the tool opens in macOS ImageIO (`sips`) as HEIC, 8-bit RGB, sRGB, no alpha, at the expected size. The watch loader (#22) is the next consumer.
- **Upgrades.** A Dependabot bump of either package changes the output bytes of every image. The images are rebuilt from the scans when that matters (#25), not on every bump.
- **Quality.** 60 is a starting point. Epic 2 confirms it, and the budgets, with the real art (#25).
- **Note, 2026-12-11.** The repository's licence, called undecided in the first point above, is now settled: MIT for the code and CC BY 4.0 for the original card text ([ADR-0018](0018-code-is-mit-and-card-text-is-cc-by-4.md)). The rest of that point is unchanged, and whether to depend on GPL tooling is still the owner's question (#111).
