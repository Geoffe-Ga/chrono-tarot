# ADR-0018: The code is MIT, and the original card text is CC BY 4.0

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-04 |
| **Decided by** | The owner, on 2026-12-04 ([#23, rulings comment](https://github.com/Geoffe-Ga/chrono-tarot/issues/23#issuecomment-7396285773), ruling 4); the file layout is the implementer's ([#105](https://github.com/Geoffe-Ga/chrono-tarot/issues/105)) |

## Context

The repository is public and had no licence file (spec section 15). With none, nobody else may copy, change, or redistribute any of it, and contributors have no stated terms.

The repository holds four kinds of material, and they do not all belong to the project in the same way:

1. **Code**: the app, the package, the scripts, the CI configuration, and the documentation around them. All of it is written for this project.
2. **Original card text**: the base text every deck's meanings start from, `Decks/base-text.json`, and the style guide it is written to, `docs/content-style-guide.md`. It is drafted for the project and approved by the owner (ADR-0004), from public-domain sources paraphrased and never quoted (#23, ruling 1).
3. **Deck scans and art.** Public-domain prints, scanned by archives and libraries and re-mastered for the watch (ADR-0005, ADR-0007). The project does not own them. What it may do with each scan depends on that scan's source.
4. **Vendored skills** under `.claude/skills/`, copied from [`Geoffe-Ga/well-worn-tools`](https://github.com/Geoffe-Ga/well-worn-tools) and not edited here.

## Decision

- **The code is under the MIT licence**, in [`LICENSE`](../../LICENSE) at the repository root. The copyright holder is `Geoffe-Ga`, the repository owner's GitHub name; neither the README nor the spec names the owner any other way. `LICENSE` holds the standard MIT text alone, so GitHub and other tools recognise it.
- **The original card text is under CC BY 4.0**, in [`LICENSE-TEXT`](../../LICENSE-TEXT) at the repository root. Its scope is exactly two files, `Decks/base-text.json` and `docs/content-style-guide.md`, and it says so. `LICENSE-TEXT` is a notice that applies the licence, names the files, and suggests a credit line. It links to the [legal code](https://creativecommons.org/licenses/by/4.0/legalcode) rather than copying it, so the binding terms are always Creative Commons' own published text.
- **Deck scans and art are covered by neither licence.** Each deck follows its own provenance record, which says where its scans came from and why they may be used and sold (ADR-0007, DATA-6). A deck ships only with that record.
- **The vendored skills keep their upstream terms.** These licences do not extend to `.claude/skills/`. When checked on 2026-12-03, none of the vendored files carried a licence file, a licence header, or a `license` field in its frontmatter, and the upstream repository had no licence either (`gh repo view Geoffe-Ga/well-worn-tools` reports none). Licensing them is a decision for that repository, not this one.

## Options considered

- **MIT for the code and CC BY 4.0 for the card text (chosen by the owner).** Each licence suits its material. MIT is the usual choice for code meant to be read and reused. CC BY 4.0 is written for prose, asks only for credit, and allows commercial use. That suits text the project wants others to be able to build on.
- **MIT for everything.** Simpler, but MIT is written for software. Its terms ("the Software", warranty of merchantability) fit prose badly, and it says nothing about how to credit adapted text.
- **CC BY-SA or CC BY-NC for the card text.** Share-alike or non-commercial terms would restrict reuse of the text more than the owner wants, and are harder to combine with other work.
- **One licence file that covers both, with sections.** One file is harder for tools to recognise. GitHub would no longer detect `LICENSE` as MIT, and a reader could not see at a glance which terms apply to which file.
- **Put the card text licence at `Decks/LICENSE`.** That places it beside `base-text.json`, but `docs/content-style-guide.md` lives elsewhere, and `Decks/` will later hold deck scans, which this licence must not appear to cover. A root `LICENSE-TEXT` that names its two files cannot be read as covering a directory.

## Consequences

- Neither card text file is on `main` yet when this ADR is accepted. Both arrive with the Major Arcana base text ([#106](https://github.com/Geoffe-Ga/chrono-tarot/pull/106)), and `LICENSE-TEXT` covers them from then on.
- Anyone may reuse the code under MIT and the card text under CC BY 4.0, with credit. That includes a competitor building on either.
- A new file of original card text is covered only once `LICENSE-TEXT` names it. Adding one means adding it to that list.
- A deck's scans and art never fall under either licence by sitting in the repository. Their terms are in their provenance record (ADR-0007).
- Contributions are taken under the licence of the file they change.
- If the owner licenses `Geoffe-Ga/well-worn-tools` later, the vendored skills take that licence with the next import. Nothing here changes.
- The rights positions behind this decision are not legal advice. A lawyer should confirm them before launch, with the rights positions in the spec's Appendix B.
