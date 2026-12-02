# ADR-0009: Adapt the Claude workflows to the workflow audit

| | |
| --- | --- |
| **Status** | Accepted; amends [ADR-0008](0008-add-claude-review-workflows.md) under its allowance for changes the workflow checks require. The owner may reverse it |
| **Date** | 2026-12-02 |
| **Decided by** | The implementer, recorded for the owner |

## Context

ADR-0008 installs three workflows from well-worn-tools and says the copies "may need small changes from their source" to pass actionlint and zizmor in its pedantic mode. Suppressions are forbidden here, including `# zizmor: ignore`.

Installing them showed three changes larger than "small":

1. zizmor's `dangerous-triggers` audit rejects the `issue_comment` trigger that `claude.yml` uses for `@claude` in conversation comments.
2. It rejects the `workflow_run` trigger that `iteration-trigger.yml` is built on.
3. A later version of `claude-code-review.yml` than the well-worn-tools copy exists in adepthood. It cancels reviews of superseded pushes, passes the PR number explicitly, and refuses to post a review of a different PR than the one it ran for.

## Decision

- `claude-code-review.yml` comes from adepthood's version, pinned, with default permissions of none, and with the verdict posted through `RALPH_BOT_PAT` when that secret exists and `GITHUB_TOKEN` otherwise.
- `claude.yml` drops `issue_comment`. `@claude` works in issues, inline review comments, and review bodies, for owners, members, and collaborators only.
- `iteration-trigger.yml` is not installed. It cannot pass the audit without a suppression, and its `RALPH_BOT_PAT` secret does not exist yet.

## Options considered

- **Suppress the two findings.** Rejected: the repository forbids suppressions, and changing that is a larger decision than this one.
- **Rewrite the iteration trigger without `workflow_run`**, for example as a step at the end of the review workflow. Possible later; it is new code, not an installation.
- **Adapt and defer (chosen).** The review verdict, which the `address-feedback` and `await-claude-review` skills depend on, works now.

## Consequences

- The verdict gate described in ADR-0008 is in place.
- `@claude` in a plain pull-request conversation comment does nothing. Use an inline review comment or a review body instead.
- Nothing posts the iteration nudge. If it is wanted, a follow-up builds it without `workflow_run`.
