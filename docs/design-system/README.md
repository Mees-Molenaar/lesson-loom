# Lesson Loom design system

## Quiet Practice

**A field notebook for turning what you learn into how you live.**

Lesson Loom should feel considered, personal, and unhurried: warm paper, deep teal ink, soft botanical tones, and enough space to think. It is a tool for practicing and reflecting, not a productivity scoreboard. Beauty comes from typography, proportion, and restraint—not decoration around every task.

This is the **target design specification**, not a claim that all of it is implemented. It builds on the teal Material 3 theme and Loom widgets already present in the working tree. This documentation change does not modify the Flutter app.

- **Visual reference:** [preview.html](preview.html) — open locally in a browser; no server, network, or dependencies. Includes light/dark modes, screen compositions, and component specimens. It is not a working app.
- **Exact target values:** [tokens.json](tokens.json) — semantic colors, type, spacing, radii, sizes, states, and motion. Plain JSON, not a DTCG/Figma import format or runtime dependency.
- **Product contract:** [../../README.md](../../README.md).
- **Implementation entry points:** [../../lib/theme/](../../lib/theme/) and [../../lib/widgets/loom/](../../lib/widgets/loom/).

## 1. Start here, agents

Before changing a screen:

1. Read this document and the relevant product requirements in the root README.
2. Inspect the actual page, shared theme, and Loom widget. The README's “implementation has not started” status and some technical-direction notes are stale; inspect code for current behavior.
3. Reuse the existing component and semantic color role. Do not paste palette hex values into page widgets or introduce a second design framework.
4. Follow this specification for new visual work. Where it differs from current code, make a deliberate, scoped shared-component/theme migration; do not mix new hardcoded colors with the old theme on one screen.
5. Preserve scheduling, privacy, navigation, and reflection behavior. A visual mockup does not authorize adding features.
6. Check both themes, long content, text scaling, empty/error states, and Android accessibility. Run the repository's required checks for Dart changes.

**Authority:** product behavior comes from the root README; intended visual/interaction design comes from this document; exact target values come from `tokens.json`; actual current behavior comes from Dart and tests. The preview illustrates the specification but never overrides it. Resolve real conflicts explicitly rather than quietly inventing a third interpretation.

## 2. What we are designing for

A useful lesson often disappears between reading it and needing it. Lesson Loom closes that gap:

**Choose a lesson → practice in real life → receive a timely reminder → reflect → revisit.**

| Concept | Meaning | Interface treatment |
| --- | --- | --- |
| Weave | A learning project around a source, subject, or goal | Container and grouping identity; not an achievement |
| Thread | One lesson, practice, or behavior | A readable instruction, with its schedule and questions |
| Schedule | When the Thread is active, relative to the Weave's start | Plain-language summary; editable structured controls |
| Notification | A reminder at a local time | Quiet time metadata; never an unlock gate |
| Question | An author-defined, open-ended prompt | Full text, given more prominence than metadata |
| Reflection | An optional written response to one question | Comfortable multiline writing space, private by default |

Only **Weave** and **Thread** use the textile metaphor. Use ordinary words for everything else. No “spindles,” “knots,” “loom points,” or “weaving streaks.”

### Non-negotiable product boundaries

- No streaks, scores, rankings, confetti, punitive red overdue counts, or failure states.
- Questions are available throughout their scheduled day, even before the notification time. Do not draw lock icons or countdowns on them.
- Unanswered questions stay on their original date in History. Never create a catch-up debt on Today.
- Paused does not mean failed. Finished does not mean every question was answered.
- Historical content retains its original instruction/question snapshot. Do not visually imply edits rewrite the past.
- Notification permission is contextual to starting a Weave. Denial must not block practice.
- Sharing exports authored content, not reflections or history. Do not imply it is a private backup.
- No accounts, social feeds, built-in AI chat, cloud sync, or stock-personality quotes.

## 3. Visual principles

### Content is the focal point

An instruction or question should be the first thing the eye finds after the page title. Secondary dates, counts, and status chips should never visually outweigh it. Keep the full instruction readable; reserve truncation for list descriptions, not the practice itself.

### Warm, not ornamental

Use flat, slightly warm surfaces, restrained borders, and rounded corners. Teal signals action and selection. Small olive and ochre accents add warmth. Avoid gradients, glass effects, texture behind text, large colored dashboards, and heavy card shadows.

### A notebook, not a checklist

Use a clear reading order and editorial whitespace. A response is a thought, not a box to tick. “Answered” describes a saved response; it does not rate learning or effort.

### Familiar controls, distinctive composition

Keep Android/Material behavior, system pickers, ripples, Back navigation, and standard input semantics. Identity lives in color, spacing, and content—not custom controls that behave unexpectedly.

### One quiet textile gesture

A simple intersecting-line mark can appear on welcome/about surfaces. It is decorative, not a new navigation symbol. Never weave line art behind authored text. Do not change the launcher icon as an incidental screen-design task.

## 4. Foundations

### Semantic color

The existing seed `#0F766E` stays. The target adds explicitly warmer neutral roles rather than relying exclusively on generated seed colors. All values, including dark counterparts and status tones, are in `tokens.json`.

| Role | Light | Dark | Use |
| --- | --- | --- | --- |
| `surface` | `#F8F7F2` | `#131C19` | Page canvas |
| `surfaceContainerLowest` | `#FFFDF8` | `#101814` | Recessed writing surface |
| `surfaceContainerLow` | `#F1F1E8` | `#1E2B25` | Cards and navigation |
| `surfaceContainerHigh` | `#E9ECE3` | `#29372F` | Dialogs and menus |
| `onSurface` | `#202C29` | `#E5EBE3` | Titles, instructions, responses |
| `onSurfaceVariant` | `#53635D` | `#B6C4BA` | Supporting copy and metadata |
| `primary` | `#0F766E` | `#8CD5C3` | Primary actions, focus, links |
| `primaryContainer` | `#D9EDE6` | `#245046` | Quiet highlighted practice/context |
| `secondaryContainer` | `#E8ECD9` | `#414A30` | Selected navigation indicator |
| `tertiaryContainer` | `#F5E6D4` | `#5D4027` | Sparing informational warmth |
| `outline` | `#748079` | `#8B9C90` | Input and control boundaries |
| `outlineVariant` | `#D7DED4` | `#3D5044` | Decorative dividers/card borders |
| `error` | `#A63832` | `#FFB4A9` | Actual validation failure or destructive action |

Pair containers with their matching `on…` role. A light theme's foreground must never be reused on a dark theme container. Use `outline`, not the faint decorative `outlineVariant`, when a border is needed to identify an input/control. Avoid lowering text opacity for a “soft” aesthetic; use `onSurfaceVariant` instead. Error is never used for unanswered questions, paused Weaves, or an empty day.

**Status is information, not decoration.** Render an explicit label plus the mapped icon where space permits. A dot can supplement the label but must not be the only signal. Colors need not be unique if icon and text distinguish the state.

| State | Tone | Icon (`Icons.*`) | Meaning |
| --- | --- | --- | --- |
| Draft | Stone | `edit_outlined` | Still being configured |
| Active | Sage | `play_circle_outline` | Schedule is running; may start in the future |
| Paused | Oat | `pause_circle_outline` | Schedule is held |
| Finished | Slate blue | `check_circle_outline` | Schedule ended or was finished manually |
| Archived | Stone | `archive_outlined` | Out of regular views; data retained |
| Answered | Teal | `check_circle_outline` | A response is saved |
| Unanswered | Stone | `chat_bubble_outline` | No response saved; no urgency implied |

The target deliberately separates answered/unanswered from lifecycle states. Current `answeredTone` and `unansweredTone` reuse Active and Paused; migrate those helpers centrally when adopting the target.

### Typography

Use the platform Material sans-serif (Roboto on Android). No new font dependency is required. Use monospace only for raw JSON and technical field paths. The visual guide's oversized editorial heading is documentation presentation, not an extra app text role.

| Flutter `TextTheme` role | Size / line height | Weight | Purpose |
| --- | --- | --- | --- |
| `headlineSmall` | 24 / 30 | 700 | Welcome or a single screen-level introduction |
| `titleLarge` | 22 / 28 | 600 | App bar, detail title, dialog title |
| `titleMedium` | 16 / 24 | 600 | Weave/Thread titles and question emphasis |
| `titleSmall` | 14 / 20 | 600 | Compact list headings |
| `bodyLarge` | 16 / 24 | 400 | Instructions, questions, reflection input |
| `bodyMedium` | 14 / 20 | 400 | Explanations and descriptions |
| `bodySmall` | 12 / 16 | 400 | Supplemental dates and counts |
| `labelLarge` | 14 / 20 | 600 | Buttons, section headers, field labels |
| `labelMedium` | 12 / 16 | 600 | Status chips, navigation labels |
| `labelSmall` | 11 / 16 | 600 | Optional count badge only; never essential instructions |

Sizes are logical/scalable units at default text scale. Flutter `TextStyle.height` is **line height ÷ font size**, not the raw line-height value. Keep sentence case. Do not uppercase user-authored content. Avoid forced small caps, centered paragraphs, and excessive letter spacing.

### Spacing and shape

Use existing `Loom.space*` tokens: **2, 4, 6, 8, 10, 12, 16, 20, 24, 32**. The target adds **48 and 64** for generous empty states or wide layouts—not ordinary card padding.

- Page inset: **16** on compact phones, **24** from 600 logical pixels wide.
- Card padding: **16**; icon-to-content gap: **12**.
- Card vertical margin: **6 per side** (normally **12 between adjacent cards**). Do not add another full list gap on top.
- Within a content group: **4–8**; between groups: **12–16**; section top: **20–24**.
- Radii: **10** small elements, **14** fields, **20** cards, **28** dialogs, **999** pills. Buttons use a capsule silhouette with minimum height 48.
- Standard icon: **24**; metadata icon: **16**; status avatar: **44** (not a tap target); large avatar: **56**.
- Empty-state plate: **72**, icon **34**. Prefer a simple outline symbol over a large illustration.
- Cards have **zero elevation**, a 1-pixel decorative border, and no default shadow. Overlays may retain Material elevation (menus 6, dialogs 10); avoid adding custom shadows as well.

### Responsive layout

Android phones are the release target. This is resilience guidance, not a desktop-release commitment.

- Below 600 logical pixels: one column, persistent Today / Weaves / History navigation at the root, 16-pixel side insets.
- At 600 and above: 24-pixel insets; center reading/forms within 640 pixels and collection pages within 840. Do not stretch a writing field across a tablet.
- Keep the existing navigation model unless a navigation redesign is explicitly in scope. No new sidebar is implied by a wider window.
- Navigation bar target height 68 is a **minimum** before device safe-area needs. Allow growth with larger text. Never force all text into fixed-height containers.
- Dialog width: at most 560, constrained to viewport minus 32. Content scrolls; actions wrap/stack if needed.
- Use `SafeArea`, scrolling, and keyboard insets. Writing and saving must remain possible with the keyboard open, in landscape, and at 200% text scale.
- Let titles wrap. On dense Weave lists only, descriptions may truncate to two lines; the full content must be reachable in detail. Chips use `Wrap`, not a rigid row.

### Motion and interaction states

Use Material route transitions and ripples; do not replace standard navigation with a custom animation system. For new local animations: 120 ms feedback, 180 ms state changes, up to 240 ms content transitions, `easeOutCubic`. Respect reduced motion; remove nonessential animation. No bouncing, breathing reminders, animated progress rings, or auto-advancing content.

Every interactive component needs default, pressed, focus, and disabled behavior; hover applies where relevant. Standard Material states are preferred. Custom state layers use the paired foreground at 8% hover, 10% focus/pressed. A visible 2-pixel primary focus indicator must remain distinguishable. Disabled content uses 38% `onSurface`; disabled fill uses 12%. Disabled controls need a nearby explanation when the reason is not obvious. Disabled is not a substitute for validation feedback.

## 5. Component contracts

| Component | Contract | Existing home |
| --- | --- | --- |
| Page shell | Centered app-bar title; contextual actions with tooltips; root destination labels always visible | `lib/app_shell.dart` |
| Card | Low surface, 20 radius, 16 padding, no elevation; tappable only if it navigates/acts | `lib/widgets/loom/loom_card.dart` |
| Section header | Label + optional neutral count; 20 top / 8 bottom; no ornamental rule necessary | `lib/widgets/loom/loom_section_header.dart` |
| Status chip/avatar | Semantic label/icon and brightness-aware tone; noninteractive by default | `lib/widgets/loom/loom_status_chip.dart` |
| Time chip | Clock + local time, secondary emphasis; not a countdown or a completion toggle | `lib/widgets/loom/loom_time_chip.dart` |
| Empty state | Icon plate → title → brief explanation → useful actions; scrollable on short screens | `lib/widgets/loom/loom_empty_state.dart` |
| Dialog | Specific title, clear consequence, secondary cancel action, explicit confirm verb | `lib/widgets/loom/loom_dialog.dart` |
| Form field | Persistent label, rounded outline, readable helper/error, no placeholder-only labels | Material `TextField` + shared theme |
| Reflection editor | Full question + context + multiline field + explicit Save; no invented autosave | `lib/pages/history_question_page.dart` |

### Buttons and action hierarchy

- One strongest action per local decision: filled primary, e.g. **Save response**, **Start Weave**, **Import as Draft**.
- Outlined secondary: **Import a Weave**, **Review schedule** (only where that action exists).
- Text tertiary: **Cancel**, **Keep existing**, **Clear filters**.
- All interactive targets must be at least **48 × 48** logical pixels, including text/icon buttons. Small chips can be visually shorter only when noninteractive or surrounded by a sufficient target.
- Destructive confirmation uses `error` / `onError`, not teal. Keep destructive actions away from the primary practice action.
- Icon-only actions need descriptive tooltips and semantic labels. Do not use a bare plus, trash can, or ellipsis as the accessible name.
- Do not make a card appear pressable if it has no action. Nested overflow actions must have their own target and must not trigger card navigation.

### Writing and validation

Use `bodyLarge` for reflections, a persistent **Your response** label, at least three visible lines, and unlimited vertical expansion within a scrollable page. Do not impose arbitrary character limits. Preserve entered text when a save/import fails. Avoid forced autofocus unless opening an explicit writing action; merely reading history should not summon a keyboard.

Use **Save response** consistently. Show **Response saved** only after the persistence layer reports success; do not promise durable saving from a visual state change alone. Editing a saved response requires the existing confirmation behavior; keep the original when canceled. Deletion is separate and explicitly confirmed. Do not silently discard unsaved edits; a discard guard is a target behavior to implement and test separately where absent.

Import errors must name the exact field and explain how to fix it. Use a readable summary plus a selectable monospace field path; never make the user hunt through a giant red JSON block. Validate the whole document before creating a Draft. Sharing copy must explain: **Includes practices and schedules. Your reflections are not included.**

### Feedback and overlays

Use an inline error near the relevant field for validation; use a snackbar for brief operation feedback. Do not hide failures only in a timed snackbar if the user must act. Show a progress indicator only for a real pending operation; prevent duplicate submission without clearing the editor. Empty content is not loading content. Dialogs should contain decisions, not entire long-form editors.

## 6. Screen recipes

These recipes describe target compositions. They do not claim all flows currently exist; check the adoption notes below before implementing.

### Today — “What do I want to practice?”

1. App bar **Today**, contextual Add Weave action.
2. Localized full date in quiet supporting text.
3. Weave grouping/title, then each scheduled Thread with full instruction.
4. Reminder times in chronological order.
5. Associated questions with neutral Answered/Unanswered state and a clear way to write a response.

Use compact groups rather than cards nested inside cards inside cards. The instruction gets `bodyLarge`; metadata gets `bodySmall`/`labelMedium`. Show all today's questions independent of reminder times. A decorative “daily inspiration” quote is not part of this screen.

Distinct empty states:

| Condition | Suggested title/body | Action |
| --- | --- | --- |
| No Weaves | **Make room for a lesson.** / Create a Weave to practice an idea and reflect on it in your own time. | Create a Weave; Import a Weave |
| Weaves, none active | **No active Weaves** / Start a Draft or resume a paused Weave when you're ready. | View Weaves |
| Active, nothing today | **Nothing is scheduled today** / Your practices will appear here on their scheduled days. | No action required |
| Future start | Explain the actual start date where known | Do not fabricate today's questions |

### Weaves — “What am I working with?”

Keep section order **Active → Draft → Paused → Finished**; hide empty headings. Each card contains status avatar, full title, optional two-line description, status label, Thread count, start information, and overflow. Whole-card navigation opens detail; overflow handles lifecycle actions. Archived Weaves remain reachable through the archive action, not a hidden gesture.

On detail, put title/description first, then lifecycle and schedule, then Threads. Each Thread makes its instruction, details, recurrence, reminders, and questions understandable. Prefer “Every Monday and Wednesday · 7 occurrences” to exposing raw recurrence JSON. Use device locale for human-facing dates/times; keep `HH:mm` and ISO dates in serialized data. Pausing must not imply lost progress.

### History — “What did I notice?”

Newest scheduled date first; retain Weave and Thread context. Questions and response previews are the main content. Show **Answered** or **Unanswered**, never **Late**, **Failed**, or **Missed day**. A filtered empty state offers **Clear filters** and differs from a genuinely empty history. Archived Weaves' retained entries remain discoverable.

Reflection detail keeps the original instruction and date close to the full question. Present the response as authored text, not a chat bubble from an assistant. Editing or deleting an existing response requires a specific confirmation.

### Create / import / start — “Let me make this mine.”

Separate authoring from activation. A successful creation/import produces a **Draft**; starting asks for a start date. Offer schedule and notification adjustments without implying the imported defaults are requirements. The import information action explains the format and exposes **Copy prompt**; do not add an AI chat button.

Before destructive deletion: **Delete this Weave?** / **This permanently deletes this Weave and its reflections. This cannot be undone.** / **Cancel** + **Delete Weave**. Before replacing a response: **Replace existing response?** / **Keep existing** + **Replace response**.

## 7. Voice and content

Calm, specific, adult-to-adult. Invite without prescribing feelings. Do not congratulate the user for generating more data or guilt them for generating less.

| Use | Avoid |
| --- | --- |
| “Nothing is scheduled today.” | “You're falling behind!” |
| “Unanswered” | “Overdue” / “Failed” |
| “Response saved.” | “Amazing! Another win!” |
| “Start when you're ready.” | “Commit to your transformation.” |
| “Your reflections are not included.” | “Share your progress with everyone.” |
| “Enable notifications in Android settings.” | Repeated permission nags |
| “This device” / “Stored on your device” | “Encrypted forever” / “Automatically backed up” |

Use **Weave** and **Thread** consistently as product nouns. Preserve user-authored capitalization and wording. The UI must not rewrite questions into a preferred coaching style. Empty-state illustration and copy should welcome, not infantilize.

## 8. Accessibility and quality bar

This design system intentionally sets a higher quality target than the README's original default-component baseline; it does not claim an accessibility audit has passed.

- Aim for WCAG AA: **4.5:1** normal text, **3:1** large text and meaningful control/icon boundaries. `verify.py` checks specified token pairs, not every rendered widget or transparency combination.
- Status always has a text label; color alone conveys nothing essential. Decorative icons/marks are excluded from semantics.
- Minimum 48-pixel hit targets; obvious focus states; logical reading/focus order; TalkBack names for actions, selected tabs, and input errors.
- Test at 320 logical pixels wide, landscape, and 200% system text scale. No clipped buttons, inaccessible Save action, or overflowing chips.
- Both light and dark follow system preference by default. The guide's theme switch is a documentation tool, not a requirement to add settings UI.
- Test keyboard and Back behavior in editors and dialogs. Do not trap focus or unexpectedly destroy input.
- Keep authored instructions/questions selectable where feasible. Never truncate the question on the writing screen.
- Privacy claims must match actual storage/export behavior. No remote font, analytics, or image dependency should be introduced merely to implement this look.

## 9. Adoption map: current versus target

The repository already contains useful implementation primitives. Extend them; do not replace them wholesale.

| Area | Observed current implementation | Target adoption |
| --- | --- | --- |
| Palette | `LoomTheme` uses `ColorScheme.fromSeed`, teal `#0F766E` | Keep seed and explicitly map the role overrides from tokens for light and dark |
| Type | Material defaults with weight overrides | Apply the documented role sizes/heights centrally |
| Spacing/cards | Existing `Loom` scale, 20-radius flat `LoomCard` | Preserve; add only missing shared tokens |
| Status | Lifecycle colors in `loom_status.dart`; answered/unanswered reuse lifecycle tones | Use target pairs; independent neutral Unanswered |
| Inputs | Some state-specific borders omit the shared radius; faint outline and translucent hint | Share the 14 radius in every border state; use sufficient outline/text contrast |
| Buttons | Filled minimum 48; outlined 44; text 40 | Verify actual hit bounds; enforce minimum 48 across interactive controls |
| Today | Lists scheduled Thread titles and times | Full instructions/questions are product-required follow-up work, not supplied by this doc |
| Reflection | Existing explicit Save/replace/delete flow, automatic focus | Preserve confirmations; separately assess unsaved edits, focus behavior, durable feedback |
| Empty states | Centered column with fixed padding | Verify scrolling and large text before reusing unchanged |
| Permission/navigation/import | Existing implementations may differ from product ideal | Follow requirements; verify actual flow; do not treat screenshots as implementation evidence |

Recommended delivery order: **shared tokens/theme → shared components → screen compositions → interaction and accessibility coverage**. Keep behavior changes separate enough to test. Do not change storage, recurrence, or notification logic as part of a palette migration.

### Flutter mapping rules

- In `lib/theme/loom_theme.dart`, build the seeded `ColorScheme` and apply target overrides centrally. JSON `onInverseSurface` maps to Flutter `ColorScheme.onInverseSurface`.
- In page widgets, read `Theme.of(context).colorScheme` and `textTheme`. Use `Loom` spacing/radii; no screen-local copies of the palette.
- In `lib/theme/loom_status.dart`, map target `container` / `onContainer` to `LoomTone`. Use `onContainer` for its small accent `color` unless a separately validated accent is needed.
- Keep JSON out of runtime parsing unless a separate tooling decision explicitly adopts it. It is a language-neutral design handoff, not a new application dependency.
- Extend shared widgets in `lib/widgets/loom/`. Keep service/store calls out of presentational primitives. Preserve keys and semantics relied on by tests.

### Definition of done for visual work

- [ ] Reuses the shared theme/tokens/components; no unexplained one-off values.
- [ ] Primary action, reading order, and status meaning are unambiguous.
- [ ] Empty, populated, validation-error, disabled, and pending states considered where relevant.
- [ ] Long titles, long questions, multiple reminders, and multiple Threads work.
- [ ] Light/dark, 320-pixel width, landscape, 200% text, keyboard, and TalkBack checked.
- [ ] No gamification, coercive copy, private data in exports, or invented product features.
- [ ] Relevant widget/integration coverage added for behavioral changes.
- [ ] `dart format lib test integration_test` and `flutter analyze` succeed for any Dart changes; include new source directories.
- [ ] Documentation, tokens, and preview agree if the system changed.

### Maintaining this reference

After editing `tokens.json`, refresh the preview's embedded offline token payload and run the token checks:

```sh
python3 docs/design-system/verify.py --sync-preview
python3 docs/design-system/verify.py
```

The verifier checks token structure, preview synchronization, local documentation links, and defined text/control contrast pairs. It does not replace real Flutter rendering, screen-reader, layout, or interaction tests. If changing a convention, update this specification and shared implementation together; record any intentionally deferred migration rather than presenting it as complete.
