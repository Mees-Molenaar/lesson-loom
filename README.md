# Lesson Loom

> Turn lessons into deliberate practice through timely reminders and thoughtful reflection.

## Design reference

The [Quiet Practice design system](docs/design-system/README.md) defines Lesson Loom's
visual language, reusable components, interaction patterns, and guidance for coding agents.
Open the [visual guide](docs/design-system/preview.html) in a browser to explore the target
light/dark design; exact values live in [design tokens](docs/design-system/tokens.json).
This is a target specification, not a statement that all designs are implemented.

## Status

This README is the agreed product specification for the first Android version. Implementation has not started yet.

## The idea

Reading or hearing useful advice is rarely enough to change behavior. A lesson needs to be remembered at the right moment, practiced in real life, and reflected on afterward.

Lesson Loom is a private, single-user application for creating and following personal learning projects. A project combines lessons or practices, a configurable schedule, notifications, and questions that encourage reflection.

For example, a user reading *How to Talk So Kids Will Listen* could create a week of practices. The app reminds them what they want to practice during the day and later asks questions that help them record concrete examples, notice missed opportunities, and consider what they might do differently next time.

Lesson Loom does not decide what a good reflection looks like. The questions are part of the project and can invite the user to reflect on mistakes, successes, observations, or anything else the author considers useful.

## Core concepts

### Weave

A **Weave** is a learning project organized around a subject, source, or goal. It contains one or more Threads and can be created manually or imported from a shareable configuration.

Examples:

- Practices from *How to Talk So Kids Will Listen*
- Giving better feedback at work
- Applying ideas from a course
- A week of mindful communication

### Thread

A **Thread** is one lesson, practice, or behavior within a Weave. A Thread can contain:

- a title;
- a short instruction or practice to remember;
- an optional longer explanation;
- a configurable schedule;
- one or more notifications;
- zero or more thought-provoking questions associated with each notification.

A Thread may notify the user more than once during an active day. For example, a morning notification can introduce the practice and an evening notification can ask reflection questions.

### Working terminology

Only **Weave** and **Thread** are settled thematic terms. Until better names are needed, the product will use clear language for the remaining concepts:

- **Schedule** for when a Thread is active;
- **Notification** for a reminder;
- **Question** for something the user is invited to consider;
- **Reflection** for the user's written response.

All authored content and reflections use plain text. Questions are open-ended, and each question has its own optional multiline free-text response. The first version does not support rich-text formatting or specialized question types such as ratings, multiple choice, or yes/no.

## User experience

A user should be able to:

1. Create a Weave manually or import one from a configuration.
2. Add and edit Threads.
3. Configure when each Thread is active and when each of its notifications appears.
4. Read the relevant practice when notified or when opening the app.
5. Receive any configured open-ended questions at the appropriate time.
6. Write and save a separate free-text reflection for each question.
7. Review earlier reflections in the context of their Weave, Thread, and date.
8. Return to unanswered past questions and answer them later.
9. Export a Weave so someone else can import and use it.

Schedules should accommodate different preferences rather than enforce one workflow. The user chooses a start date for a Weave, and Thread schedules are defined relative to it. A Thread can:

- appear once;
- repeat daily for a configured period;
- repeat on selected weekdays;
- run for a fixed duration or continue until the user stops it;
- start later than other Threads in the same Weave;
- run at the same time as one or more other Threads.

Each notification uses a configurable local time. Times follow the Android device's current time zone, so an `08:00` notification remains at 08:00 local time when the user travels. Imported schedule offsets, recurrence rules, and notification times are editable defaults rather than fixed instructions.

Questions for the current day are visible throughout that day; a notification is a reminder and does not unlock them. Unanswered questions remain attached to their original scheduled date and can be answered from history. They do not move into the next day's current questions.

## Creating and starting a Weave

On first launch, the empty Today view briefly explains the purpose of Lesson Loom and offers two primary actions: **Create a Weave** and **Import a Weave**.

A manually created or imported Weave begins as a Draft. The user can review and edit its Threads, schedules, notification times, and questions before activating it. Activation requires a start date, which may be today or a future date. A future start does not create questions or send notifications early.

Lesson Loom requests Android notification permission contextually when the user activates their first Weave, rather than requesting it immediately at launch. Refusing permission does not prevent activation or use of the in-app Today view.

## First-version views

### Today

The Today view shows every currently active Thread, grouped by Weave. It displays the practices and questions scheduled for the current day, indicates which questions have responses, and lets the user answer them. Opening a notification takes the user directly to its relevant Thread or question.

### Weaves

The Weaves view lists the user's Draft, Active, Paused, Finished, and Archived Weaves. From here the user can create, import, inspect, edit, start, pause, resume, archive, or export a Weave.

### History

The History view groups reflections and unanswered past questions by their scheduled date. The user can filter it by Weave and Thread. A response remains editable and deletable indefinitely, but the app asks for confirmation before an existing response is changed or deleted. If authored content is edited, historical occurrences retain a snapshot of the original instruction and question; changes apply only to future occurrences.

Lesson Loom may show neutral information such as answered or unanswered questions and progress through a finite schedule. It does not use scores, streaks, leaderboards, or failure states.

## Portable Weave configuration

Weaves are portable. The same configuration format is used for:

- importing content generated during a conversation with an LLM;
- importing content shared by another person;
- exporting a Weave from Lesson Loom;
- advanced manual editing outside the app.

The format is documented, versioned, human-readable JSON designed to be straightforward for an LLM or person to produce.

A shared configuration contains the Weave's authored content, suggested schedule, and suggested notification times, but never includes the owner's reflections, completion history, or other private data.

Before importing, Lesson Loom presents a preview and allows the user to review or adjust the Weave. Schedules and notification times are imported as editable defaults so the recipient can adapt them to their routine. Every import creates a new, independent Weave. Editing it does not affect the shared source, and importing the same configuration again creates another Weave. Technical identifiers are optional in imported JSON; Lesson Loom generates any that are missing. Exported configurations include identifiers to produce a stable, canonical document.

Version one supports two import paths:

- paste raw JSON, primarily for content created with an LLM or edited manually;
- open a `.lessonloom.json` file shared by another user.

Export creates a `.lessonloom.json` file and opens the Android share sheet. A recipient can open the file directly in Lesson Loom. Encoded links and Base64 share codes are not part of version one because files do not have practical link-length limits. None of these transports provide secrecy; the configuration is intentionally inspectable and contains no reflections.

A version-one configuration looks like this:

```json
{
  "format": "lesson-loom",
  "version": 1,
  "weave": {
    "id": "thoughtful-communication",
    "title": "Thoughtful communication",
    "description": "Practice responding with empathy for one week.",
    "threads": [
      {
        "id": "acknowledge-feelings",
        "title": "Acknowledge feelings",
        "instruction": "Name the feeling you observe before offering advice.",
        "details": "Listen first and describe the feeling without judging it.",
        "schedule": {
          "startOffsetDays": 0,
          "recurrence": {
            "type": "daily"
          },
          "end": {
            "type": "after_days",
            "days": 7
          }
        },
        "notifications": [
          {
            "id": "morning-practice",
            "time": "08:00",
            "message": "Today, acknowledge a feeling before offering advice.",
            "questions": []
          },
          {
            "id": "evening-reflection",
            "time": "20:00",
            "message": "Take a moment to reflect on today's practice.",
            "questions": [
              {
                "id": "missed-opportunity",
                "text": "When could you have acknowledged a feeling today?"
              },
              {
                "id": "next-time",
                "text": "What might you say differently next time?"
              }
            ]
          }
        ]
      }
    ]
  }
}
```

The user chooses the Weave's start date when activating it. `startOffsetDays` is a non-negative, zero-based integer relative to that date, allowing Threads to start together or in sequence.

Version one supports these recurrence objects:

- `{ "type": "once" }` for a single occurrence;
- `{ "type": "daily" }` for every calendar day;
- `{ "type": "weekdays", "days": ["monday", "wednesday"] }` for selected weekdays.

Weekday values are full lowercase English names and must be unique. The `days` array cannot be empty.

A `once` recurrence has no `end` field. A repeating schedule requires one of these end objects:

- `{ "type": "after_days", "days": 7 }`, measured in calendar days from the Thread's start;
- `{ "type": "after_occurrences", "occurrences": 7 }`, measured by the number of active Thread days;
- `{ "type": "never" }`, until the user stops or changes it.

Day and occurrence counts are positive integers. Schedule values are structured JSON rather than natural-language instructions. Notification times use 24-hour `HH:mm` values, occur on each active Thread day, and are interpreted in the device's current local time zone. Array order determines the display order of Threads and questions; notifications are displayed and delivered in time order.

### Import validation

Lesson Loom validates the complete configuration before creating a Draft. Version one requires:

- `format` to equal `lesson-loom` and `version` to be supported;
- a non-empty Weave title and at least one Thread;
- a non-empty title and valid schedule for every Thread;
- at least one valid notification per Thread;
- valid 24-hour notification times and non-empty notification messages;
- non-empty text for every question;
- unique supplied identifiers within their relevant scope.

A notification may contain no questions, allowing it to serve only as a practice reminder. Identifiers on Weaves, Threads, notifications, and questions are optional during import and generated when missing; exported JSON always includes them. Unknown fields, duplicate supplied identifiers, and values outside the documented structure are rejected rather than silently ignored.

A validation failure rejects the entire configuration rather than importing partial content. The app reports the exact field and reason so the user or an LLM can correct it.

### LLM-assisted authoring

The import screen's app bar has an **information button**. Tapping it opens the current format rules and a complete example, with a **Copy prompt** button. The user pastes that prompt into any LLM conversation together with a description of the Weave they want. The LLM is instructed to return only valid JSON. The user then pastes that JSON into Lesson Loom, reviews validation feedback, and imports it as a Draft. A single wrapping markdown code fence around the pasted JSON is stripped automatically.

The prompt text lives in `lib/prompts/import_prompt.dart` and is the only format contract the LLM sees; keep it in sync with the parser in `lib/models/weave.dart`.

Agents and agent harnesses can author import documents with the `lesson-loom-weave` skill (`.pi/skills/lesson-loom-weave/`). It contains the same format specification, design guidance, and a validator that runs the app's own parser on a generated document:

```sh
dart run .pi/skills/lesson-loom-weave/scripts/validate_import.dart <file.json>
```

Lesson Loom does not send content to an LLM, connect to an LLM directly, or manage API keys in version one.

## Weave lifecycle

A Weave has one of the following states:

- **Draft:** it is still being configured and does not send notifications;
- **Active:** its current Threads follow their schedules and can send notifications;
- **Paused:** its schedule and reflections are retained, but notifications and progression are temporarily stopped;
- **Finished:** its finite schedule has ended; indefinite Weaves remain Active until stopped;
- **Archived:** it is hidden from regular views but remains available with its reflections intact.

A paused Weave resumes from where it stopped rather than silently skipping the paused period. A Weave becomes Finished after all finite Thread schedules end and no indefinite Thread remains, or when the user finishes it manually. Archiving a Weave stops its notifications.

## Privacy and storage

Lesson Loom is personal, private, and device-local in its first version. Android is the initial target platform.

- It is designed for one user, not classrooms, teams, or social feeds.
- No account is required.
- Weaves, schedules, and reflections are stored on the user's device.
- Cross-device synchronization, cloud backup, and full private backup and restore are outside the first-version scope.
- Clearing the app's data or uninstalling it may permanently remove reflections; sharing a Weave is not a backup because reflections are excluded.
- Reflections are not included when sharing a Weave.
- Importing a Weave does not connect the recipient to its author.
- Shared content should be inspectable before it is imported.
- A Weave can be permanently deleted, together with all of its reflections, only after an explicit destructive-action confirmation.
- A denied Android notification permission does not prevent the app from working. Today and History remain available, and the app explains how to enable reminders without repeatedly pressuring the user.

## Product principles

- **Practice over passive consumption.** Help users apply lessons rather than merely collect them.
- **Reflection without judgment.** A missed opportunity is useful information, not a failed score.
- **Author-controlled questions.** The app delivers the configured questions instead of prescribing a reflection method.
- **Flexible scheduling.** The routine adapts to the user.
- **Portable by design.** Weaves can be authored manually, generated with an LLM, exported, and shared.
- **Private by default.** Personal reflections stay separate from shareable learning material.
- **Simple language.** Loom terminology should add character without making the interface difficult to understand.

## Technical direction

- The application is built with Flutter and initially targets Android with application ID `com.cabbagemees.lesson_loom`.
- Presentation state is managed with the `flutter_bloc` package.
- Local data is stored in SQLite through Drift, with schema migrations as the model evolves.
- Notifications use Android's best-effort scheduling and do not request exact-alarm access; battery-saving modes may delay delivery.
- The database relies on Android's application sandbox and is not additionally encrypted in version one.
- Code is organized primarily by page. Each page owns its UI, page-specific widgets, BLoC files, and page-specific models. Reusable widgets live directly in a top-level `widgets` directory. Drift code and repositories use top-level `database` and `repositories` directories. Scheduling, notifications, and Weave configuration handling live in named subdirectories under `services`. Cross-page data contracts are kept next to the repository or service that owns them rather than in a generic top-level `models` directory.
- Navigation uses Flutter's native `Navigator` with typed page constructors and `MaterialPageRoute`; version one does not require `go_router` or a declarative routing package.
- Business rules, persistence, and notification scheduling remain outside widgets and are exposed through repository or service boundaries so BLoCs can be tested independently.

## Explicitly outside the first version

- Accounts, multiple users, classrooms, teams, and social features.
- Scores, streaks, leaderboards, and other gamification.
- Specialized question types and rich-text content.
- Cloud synchronization and full private backup or restore.
- iOS, web, and desktop releases.
- Specific accessibility requirements beyond the default behavior of the Android and Flutter components used.
- Encoded import links and Base64 share codes.
- Built-in LLM access or API-key management.
