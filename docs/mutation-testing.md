# Mutation testing TarotCore

Mutation testing changes the code one small way at a time and runs the tests against each change. A change the tests catch is *killed*; one they miss is a *survivor*, and shows something no test checks. `docs/SPEC.md` QE-10 asks for at least 80% of TarotCore's mutants killed, before each release. It is not a merge gate, so it is in neither `scripts/check-all.sh` nor CI.

## Running it

```bash
scripts/mutation-test.sh                               # every mutant, about 20 minutes
scripts/mutation-test.sh --list                        # print the mutants and stop
scripts/mutation-test.sh --only MoonPhase.swift:64     # only the mutants whose id contains this text
```

Run it on a Mac with the selected Xcode's Swift and nothing else building. Commit TarotCore, its tests and the tool first: it refuses to run otherwise, so that a score belongs to a commit. It stops when less than 5,000 MB of disk or 2,000 MB of memory is free.

Interrupt it whenever you like. Each result is recorded in `.build/mutation/<commit>.jsonl`, which git ignores, and running it again at the same commit goes on from there. Delete that file to start again.

Before a release, run it, go through the survivors, and update the score and the two lists below.

## The last score

**365 of 381 valid mutants killed (95.8%)**, at commit 4c86aff, in a run that finished on 2026-12-27. Only documentation changed between that commit and the one that recorded this score.

| Mutants | Killed | Survived | Timed out | Do not compile |
| --- | --- | --- | --- | --- |
| 453 | 365 | 14 | 2 | 72 |

The mutants took 18 minutes in total. The run was interrupted once and resumed, as described above.

Tests added for #61 killed 14 of the 28 mutants that survived the first full run, at e54402f: 351 of 381 (92.1%), with 28 survivors and the same 2 loops, in 19 minutes.

## What counts

| Outcome | Meaning | In the score |
| --- | --- | --- |
| killed | it compiles, and a test fails or the test process crashes | killed |
| survived | it compiles, and every test passes | not killed |
| timed out | the build or the tests passed a limit on time, memory or CPU time, and were stopped | not killed |
| does not compile | the compiler rejects it | left out |

Score = killed / (killed + survived + timed out). Counting a loop as not killed understates the score on purpose. The run fails below 80%, when no mutant is valid, and when it cannot read a result as one of the four.

A change that leaves a variable unused or never changed "does not compile", because the package treats warnings as errors.

The changes are: comparisons negated and moved by one, `&&` and `||` swapped, conditions negated, arithmetic swapped, Boolean literals flipped, number literals raised by 1, ranges opened or closed, ternaries swapped, statements and early exits removed, and a function's body replaced by `nil`, an empty value, zero, `true` or `false`. Text in comments and strings is left alone. A number changes only by 1, so the run says nothing about a smaller slip in a decimal constant.

It works on a copy of TarotCore, its tests and `Package.swift` in a temporary folder and never edits the source tree. The copy's `Package.swift` is the real one with the branch for the other modules switched off, so the compiler settings cannot drift. Each run first proves itself: the unmutated tests must pass and must not be zero, and a deliberate fault must fail them.

## Survivors, and why each is accepted

"Equivalent" means that no input the code can be given tells the mutant from the original.

| Mutant | Change | Verdict |
| --- | --- | --- |
| `CardSearch.swift:52:37:move-boundary` | `<` to `<=` on `(rank, index)` | Equivalent. Every match has its own index, so two pairs are never equal. |
| `Contrast.swift:41:38:move-boundary` | `>` to `>=` between the two text shades | Equivalent. It matters only when black and white text have the same ratio on a colour. None of the 16,777,216 8-bit colours does that, checked one by one outside the tests; the closest differ by 2e-7. |
| `Contrast.swift:77:18:move-boundary` | `<=` to `<` at 0.04045 | Equivalent. A channel is a whole number over 255, and none equals 0.04045: 10 is below it and 11 above. |
| `DailyCardPeriod.swift:40:43:increment-number` | `reach`, 72 to 73 hours | Accepted, not equivalent. `reach` is a margin over the 51 hours a period can need, and the tests hold it to be enough. An hour more reads slightly more of the journal and changes no answer. |
| `DailyCardPeriod.swift:40:48:increment-number` | `reach`, 3600 to 3601 | Accepted, for the same reason: 72 seconds more. |
| `DailyCardPeriod.swift:61:46:increment-number` | `halfDay`, 12 to 13 hours | Equivalent. The code needs only a time well inside the day, and one well inside the next. One hour later is on the same two dates. |
| `DailyCardPeriod.swift:61:51:increment-number` | `halfDay`, 3600 to 3601 | Equivalent, for the same reason: 12 seconds later. |
| `MoonPhase.swift:60:65:increment-number` | 36 to 37 hours after midnight | Equivalent. A day is 23 to 25 hours long, so both land inside the next day, and only its midnight is used. |
| `MoonPhase.swift:60:70:increment-number` | 3600 to 3601 | Equivalent, for the same reason: 36 seconds later. |
| `MoonPhase.swift:63:17:move-boundary` | `endAngle < startAngle` to `<=` | Equivalent. The moon gains 11 to 15 degrees on the sun in a day, so the two are never equal. |
| `MoonPhase.swift:64:19:increment-number` | 360 to 361 | Equivalent in practice. After a new moon the end angle is between 0 and about 15 degrees, and 1 degree more stays in the same quarter. Only an angle of exactly 0 at midnight would differ. |
| `MoonPhase.swift:106:17:move-boundary` | `turn < 0` to `<=` | Equivalent in practice. Only an angle of exactly 0 would differ, and it would name the same phase. |
| `NoteSanitizer.swift:62:19:flip-boolean` | `afterCR` starts true | Equivalent. It drops a line feed only when that is the note's first character, and the white space at the start of a note is trimmed anyway. |
| `RunningOrder.swift:9:47:move-boundary` | `<` to `<=` on `(order, index)` | Equivalent. Each card has its own position, so two pairs are never equal. |

## Mutants that loop

Both make the loop in `StandardOrder.roman` run for ever while it appends to a string. The memory limit stops them. A test cannot fail while the code under test never returns, so they stay listed here and count against the score.

| Mutant | Change | Why it loops |
| --- | --- | --- |
| `StandardOrder.swift:17:23:negate-comparison` | `remaining >= value` to `<` | `remaining` only falls, so it stays below `value` |
| `StandardOrder.swift:19:19:swap-arithmetic` | `remaining -= value` to `+=` | `remaining` only grows, so it stays at or above `value` |

## Keeping a loop from taking the Mac down

An early version of the tool stopped `swift test` at its time limit and left the test helper running: `swift test` starts `swiftpm-testing-helper` in a process group of its own, so killing the command's group misses it. Two helpers grew to about 53 GB and 33 GB on 2026-12-24, and the Mac restarted ten minutes later, very probably because of them (#61). `scripts/ci/mutation/processes.py` now does this:

- It owns the command, its descendants, and every process that names a path in the run's own copy. It never picks a process by its name, so other Swift tests on the Mac are safe.
- About seven times a second it reads their memory and the Mac's. It kills them all when a test process passes 1,000 MB, when the time runs out, or when a reading fails, and stops the whole run when the Mac has under 2,000 MB available.
- It goes on to the next mutant only when none of them is left.
- The test processes inherit a hard limit on CPU time from the system: ten times what the unmutated run uses, and at most 30 seconds.

Two limits of this are worth knowing:

- If the script itself is killed with SIGKILL, only the CPU limit is left. The memory report of 2026-12-24 (`JetsamEvent-2026-12-24-171520.ips`) shows 52,489 MB after 766 CPU seconds for the largest helper, about 68 MB a second, so 30 seconds is roughly 2 GB. That is an estimate from one crash, not a measurement of the limit.
- On a busy Mac the readings can be further apart. The longest gap in the first full run was 1.39 s, during `Contrast.swift:70:17:increment-number`, at the moment the Mac also had the least memory available. Other work was allowed on it then, and the cause was not found. A gap over 1 second prints a warning and does not stop the run.
