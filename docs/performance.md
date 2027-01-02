# Performance

How the three budgets of `docs/SPEC.md` 12.5 are measured, and what was measured. Only a real watch can show that a budget is met. **No watch has been measured yet** ([#59](https://github.com/Geoffe-Ga/chrono-tarot/issues/59)).

## The budgets

| Budget | What is timed | Limit |
| --- | --- | --- |
| NFR-1 | Launch, from the start of the process to the first frame of Draw | 1 second |
| NFR-2 | Choosing a card: the signpost "ChooseCard" | 10 ms |
| NFR-3 | The morph, the turn, the gradient behind the orb, and the orb's glimmer and sparks | No hitches |

**Why the first frame ends a launch.** The orb takes a tap from the first frame, before the deck has been read. A draw asked for that early waits for the deck.

**What "ChooseCard" covers.** It starts when the draw service gets the request, and ends when the card, which way up it lies and the file of its art are known. The save that follows has a signpost of its own, "SaveDraw". The wearer waits for both before the reveal, so record both. The budget is read as the first alone.

## The watch to use

| System | Slowest watch | Why |
| --- | --- | --- |
| watchOS 26 | Series 6 | The oldest chip that runs it, the S6. It runs watchOS 26 up to 26.6.1 |
| watchOS 27 | Series 9, or Ultra 2 | The oldest chip that runs it, the S9 |

If only one watch can be had, use one with watchOS 26: it has the older chip.

The versions come from Apple's [compatibility table](https://support.apple.com/en-us/118490) and [watchOS page](https://www.apple.com/os/watchos/), and the chips from its [comparison page](https://www.apple.com/watch/compare/?modelList=watch-series-8%2Cwatch-series-9%2Cwatch-se-3), all read on 2026-12-28. Apple gives no speed for one of these watches against another, so "slowest" is judged by the age of the chip. Two things follow:

- Series 7, Series 8, SE (2nd generation) and the first Ultra may be about as slow as Series 6. Apple called both the [S6](https://www.apple.com/newsroom/2020/09/apple-watch-series-6-delivers-breakthrough-wellness-and-fitness-capabilities/) and the [S8](https://www.apple.com/newsroom/2022/09/apple-reveals-apple-watch-series-8-and-the-new-apple-watch-se/) 20 percent faster, each over an earlier watch, and never compared the two. Any of them is a fair stand-in.
- The first Ultra draws more pixels than Series 6 with a chip of about that age, so it may be the harder test of NFR-3. Measure frames on it too if you can.

## Measuring on a watch

Nobody has run these steps on a watch yet. Correct them here if one is wrong. A watch with watchOS 27 needs Xcode 27.

### 1. Build and install

A Debug build's times mean nothing, so build Release. Until `Decks/` holds a deck, a Release build has none and Draw shows its failure screen, so the command also puts the development packs in. `TEAM` is your Apple developer team's identifier. Never upload this build.

```bash
xcodebuild build -project App/ChronoTarot.xcodeproj -scheme "ChronoTarot Watch App" \
  -configuration Release -destination "generic/platform=watchOS" -derivedDataPath .build/perf \
  -allowProvisioningUpdates DEVELOPMENT_TEAM=TEAM EXCLUDED_SOURCE_FILE_NAMES=
xcrun devicectl list devices
xcrun devicectl device install app --device "NAME OF THE WATCH" \
  ".build/perf/Build/Products/Release-watchos/ChronoTarot Watch App.app"
```

Then restart the watch, unlock it, leave it on its charger for a few minutes, and turn Low Power Mode off. Open the app once and close it.

### 2. Launch

1. Open Instruments, choose the **App Launch** template, then the watch and ChronoTarot at the top.
2. Record until Draw shows, then stop. Do it five times, with the app closed each time.
3. For each, read the time from the start of the process to the end of the first frame's rendering. Write down the median and the slowest.

If Instruments does not offer the template for the watch, film the watch with an iPhone in slow motion at 240 frames a second. Count the frames from the finger leaving the icon to the orb showing, and divide by 240. That includes the system's own opening animation, so say that the number was filmed.

### 3. Choosing a card

1. Choose the **Logging** template, the watch and ChronoTarot, and record.
2. Wait until the deck's name shows, then draw ten cards, putting each away with a swipe. The first draw after a launch can include reading the deck, so do not hurry it.
3. Under **os_signpost**, open `com.creekmasons.ChronoTarot`, then **Draw**. The summary gives the average and the longest of "ChooseCard" and of "SaveDraw".
4. Choose a deck that is sold, if one can be had, and do it again. The store is asked who owns it on every draw, which is slower.

### 4. Frames

1. Choose the **Animation Hitches** template, the watch and ChronoTarot, and record.
2. Leave Draw alone for ten seconds, for the gradient. Then draw five cards, open one card's detail, and scroll a group in Reference from end to end.
3. Write down how many hitches there were, the longest, and what was moving.

If Instruments does not offer the template for the watch, film the reveal in slow motion and look for a frame that is held.

## Results on a watch

| Date | Commit | Watch, watchOS | Launch: median, slowest | Choose a card: average, longest | Save the draw: average, longest | Hitches: count, longest |
| --- | --- | --- | --- | --- | --- | --- |
| Not yet measured | | Series 6, watchOS 26 | Not yet measured | Not yet measured | Not yet measured | Not yet measured |
| Not yet measured | | Series 9 or Ultra 2, watchOS 27 | Not yet measured | Not yet measured | Not yet measured | Not yet measured |

## Simulator numbers: indicative only

**These do not show that any budget is met.** The simulator runs on the Mac's own processor, here an Apple M4, which is far faster than a watch's. They show only which steps cost the most.

A Release build with the two development packs, on the 46 mm watchOS 26.2 simulator with Xcode 26.3, on 2026-12-28. Temporary signposts, since removed, timed 7 launches and 10 draws, with a journal of at most 20 entries. Times are medians.

| Step | Where | Time |
| --- | --- | --- |
| Process start to the app's own code | Before the app | 153 ms |
| Opening the journal | Main actor, before the first frame | 14 ms |
| Opening the settings | Main actor, before the first frame | 1 ms |
| Process start to the root view appearing | | 234 ms |
| Reading the packs' files, after the first view | Off the main actor | 7 ms |
| Decoding and checking the packs | Off the main actor | 6 ms |
| Process start to the deck's name | | 276 ms |
| Choose a card, before the store was asked only for a deck that is sold | Off the main actor | 7.2 ms |
| Choose a card, after | Off the main actor | 0.17 ms |
| Save the draw | Off the main actor | 3.1 ms, longest 18.5 ms |
| Decoding the card's art, as it turns | Off the main actor | 2.9 ms, longest 29.7 ms |

Frames were not measured on the simulator. The development packs' art is plain, so real art will take longer to decode.
