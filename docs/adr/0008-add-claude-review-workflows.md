# ADR-0008: Add the Claude review workflows

| | |
| --- | --- |
| **Status** | Accepted; installation waits on a repository secret |
| **Date** | 2026-12-02 |
| **Decided by** | The owner, on the scoping sheet (`d9-automation`) |

## Context

The 40 distributable skills from well-worn-tools are imported. well-worn-tools also ships workflows and bundles that need repository secrets, so none was installed unasked. The question was how much of that automation this repository should run.

One constraint is particular to this project: an agent in a Linux session can lint and can test the pure-Swift core, but cannot build or run the watch app, which needs a Mac.

## Decision

Install the three review workflows from well-worn-tools: `claude-code-review.yml`, `claude.yml`, and `iteration-trigger.yml`.

The Ralph loop and the scheduled maintenance scans are not installed now. Ralph is worth revisiting once the first epic gives CI a build that can judge what a Linux worker cannot.

## Options considered

- **Skills only.** Nothing to set up, and no independent review of pull requests.
- **Add Claude review (chosen).** Every pull request gets a second read and a verdict, for one secret.
- **Review plus the Ralph loop.** Works the backlog in parallel lanes, but its house rules and gate scripts assume Python and TypeScript, and its workers cannot compile SwiftUI on Linux.
- **Everything.** Adds scheduled scans, which have nothing to scan until there is code.

## Consequences

- The workflows are **not** part of the pull request that adds this ADR. The review workflow fails outright when `CLAUDE_CODE_OAUTH_TOKEN` is missing, so installing it first would turn every pull request red.
- Order of work: the owner adds the `CLAUDE_CODE_OAUTH_TOKEN` secret, and `RALPH_BOT_PAT` if the iteration trigger should post as the owner. Then one pull request adds the three workflows.
- That pull request has to pass this repository's own workflow checks (actionlint, and zizmor in its pedantic mode), so the copies may need small changes from their source.
- `iteration-trigger.yml` looks for a workflow named `CI`. This repository's workflow has that name.
- Once installed, the `address-feedback` and `await-claude-review` skills have a verdict to act on.
- The workflows act only for the repository's owner and members. That gate stays, because the repository is public.
