# ADR-0034: The draw control opens the app and asks Draw for its ordinary draw

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it |
| **Date** | 2026-12-26 |
| **Decided by** | The implementer of #56, with the coordinating session's ruling on the issue's scope, recorded for the owner |
| **Extends** | [ADR-0028](0028-the-widget-extension-is-a-thin-target-over-a-widgets-module.md): the extension now holds a widget and a control. [ADR-0029](0029-the-draw-intent-runs-in-the-app-process-on-the-root-the-app-registers.md): a third thing the app registers for its intents |

## Context

FR-SYS-5 wants a control that draws a card, if watch apps can have one. They can: WidgetKit's controls are available from watchOS 26.0, and Apple says they go in Control Center, the Smart Stack, and the Action button on Apple Watch Ultra ([WWDC25, What's new in watchOS 26](https://developer.apple.com/videos/play/wwdc2025/334/)).

Issue #56 asked for the control to run `DrawCardIntent`, with no new intent and no second draw path. That intent cannot do it:

- **It would run in the wrong process.** "For WidgetKit controls in a Widget extension, the system runs the control's app intent from the extension in the background", whatever its `supportedModes` say ([Configuring the runtime behavior of your app intents](https://developer.apple.com/documentation/appintents/configuring-the-runtime-behavior-of-your-app-intents)). The extension only reads the journal ([ADR-0033](0033-the-widget-reads-the-journal-read-only-and-the-app-reloads-it.md)) and has no draw service.
- **It would show nothing.** Its answer is a dialog, and Apple documents no way for a control to show one.
- **It cannot be kept in the app on watchOS 26.** `allowedExecutionTargets`, which would do so, needs watchOS 27.

## Decision

**The control's button runs `DrawControlIntent`, an `OpenIntent` whose one job is to open the app and ask Draw to draw.** This is Apple's documented way for a control to open its app ([Creating controls to perform actions across the system](https://developer.apple.com/documentation/widgetkit/creating-controls-to-perform-actions-across-the-system)). The issue's "no new intents" was there to prevent a second draw path, and there is none: the press calls `DrawModel.requestDraw()`, which the orb calls, and Draw's view completes it. So the generator, the service, the save, the reveal and the haptics are the orb's.

**The extension cannot draw.** The intent holds a `DrawControlRequests`, which only the app registers, in `registerIntents(with:)`. The extension still links `Widgets` alone.

**A press is a request made now, and is never stored.** `CompositionRoot.drawFromControl()` acts at once, so no change of page or scene, and no relaunch, can ask again.

| When it is pressed | What happens |
| --- | --- |
| Any page, or a card on show | Draw comes on screen and draws, as the orb or Double Tap would |
| The app was not running | Draw waits for the deck, then draws once |
| The deck cannot be read | Draw's failure screen shows. Nothing is drawn, then or after a Retry |
| A draw is running, or its card is still turning over | Draw comes on screen, and the press is otherwise ignored (FR-DRAW-7). So two quick presses draw one card, and a press after the card has landed draws another |
| Settings, card detail or a delete question is open | It is put away, and Draw draws |
| A note is being written, on Draw or in the Journal | The note stays, and the press is dropped, as a widget's link is. A link tapped before it is still followed |
| A widget's link was tapped just before, and is not followed yet or its card is still being read | The later tap wins: the link changes nothing, and Draw draws. A link tapped after the press is followed as during any draw: its card opens, and the draw finishes on Draw and is saved |

**It is an ordinary draw.** It neither draws nor changes the card of the day (FR-DAY-3).

**The intent is in `Widgets`, and the control in the extension.** Both processes need the intent's type, and `Widgets` is the module both link. `ControlWidget` needs macOS 26, and the package also builds for an older Mac host, so the control is a few lines in the extension over the package's label, kind and words, as the widget's families are. The extension's `@main` is now a `WidgetBundle`.

**Shortcuts does not list the intent.** `isDiscoverable` is false: "Draw a card" there is `DrawCardIntent`, which answers without opening the app.

## Options considered

- **`DrawCardIntent` in the extension, with a draw service and a writable journal.** A second process would write the journal, against ADR-0029 and ADR-0033, and the wearer would see no card.
- **`DrawCardIntent` on watchOS 27 alone, through `allowedExecutionTargets`.** Nothing on watchOS 26, and still no card on screen.
- **A foreground mode, `openAppWhenRun` or `LiveActivityIntent` on `DrawCardIntent`.** The first is overridden for controls. The second would open the app for Siri too, against FR-SYS-1. The third would call a draw a Live Activity.
- **A control that opens Draw and draws nothing.** One more tap, and not what FR-SYS-5 asks for.
- **No control.** On an Ultra the Action button can run a shortcut, which can hold "Draw a card", but Control Center would have nothing.
- **A pending request that the root view follows, as it follows a widget's link.** A link needs the journal first; a press needs nothing, and a stored request is one that could be answered late or twice.

## Consequences

- A Debug simulator build with Xcode 26.3 puts `DrawControlIntent` in the `Metadata.appintents` of both the watch app and the extension, from the static `Widgets` library, with no `AppIntentsPackage`. `DrawCardIntent` and `LookUpCardIntent` stay in the app's alone.
- The control's kind, `DrawCard`, is stored by the system wherever the wearer has put the control, so it never changes.
- No UI test presses the control: XCTest cannot place one. AppShell's tests cover what a press does.
- A watch must confirm that the control appears in all three places, that a press opens the app and draws both when the app is running and when it is not, and what a locked watch does.
