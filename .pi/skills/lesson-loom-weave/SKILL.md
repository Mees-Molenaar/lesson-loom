---
name: lesson-loom-weave
description: >-
  Design and generate Lesson Loom weave import documents (JSON, format
  "lesson-loom", version 1) that can be pasted into the Lesson Loom app's
  import screen. Use when the user asks to create, plan, or author a
  practice plan, habit plan, reflection schedule, "weave", or import JSON
  for Lesson Loom, or asks what a Lesson Loom import document looks like.
---

# Lesson Loom Weave

Generate a valid Lesson Loom import document for the user's practice plan.

Lesson Loom is a personal practice app. A **weave** is a plan of practice
**threads**: each thread runs on a schedule, and at set times the app sends a
notification reminding the user to practice, optionally with reflective
questions to answer. Every import is created as a draft; the user picks the
start date when activating the weave.

## Workflow

1. **Gather what you need** — ask only about what is missing from the user's
   request:
   - What do they want to practice? (One or more distinct practices.)
   - How long should it run? (e.g. 7 or 30 days, or open-ended.)
   - How often? (Every day, or one-off milestones/reviews.)
   - What times of day fit each practice?
   If the user's request already answers these, do not re-ask — just design.
2. **Design the weave** following the design guidance below.
3. **Generate the JSON** following the format specification below exactly.
4. **Validate it**:
   - In the lesson_loom repo, run the app's own parser on the document
     (from the repo root):

     ```sh
     dart run .pi/skills/lesson-loom-weave/scripts/validate_import.dart <file.json>
     ```

     Fix every reported error and re-run until it prints `OK`.
   - Outside the repo, re-read your document against the format specification
     and output rules below and check every required field, default, and
     value range by hand.
5. **Deliver it**: present the document in one fenced JSON code block the
   user can copy, with at most a sentence or two about the choices you made
   (duration, times, questions). Mention they can adjust anything in the app
   after importing — imports land as editable drafts.

## Format specification (format "lesson-loom", version 1)

The document is a single JSON object with exactly this envelope:

```json
{
  "format": "lesson-loom",
  "version": 1,
  "weave": { ... }
}
```

### weave

- `title` (string, required, non-empty): a short name for the practice, e.g. "Writing Habit".
- `description` (string, optional): one or two sentences describing the practice and how long it lasts.
- `threads` (array, required): at least one thread.
- `id` (string, optional): omit it; the app generates one.
- `status` (string, optional): omit it for new imports; imported weaves always start as drafts.
- `startDate` (string, optional, `yyyy-MM-dd`): omit it; the user picks the start date when activating the weave.

### thread

- `title` (string, required, non-empty): a short name for one practice, e.g. "Morning pages".
- `instruction` (string, optional, default `""`): what the user should do when the reminder arrives. Always provide it: concrete and doable in 5 to 30 minutes.
- `schedule` (object, optional, default a daily schedule from day 0 with no end):
  - `startOffsetDays` (integer, required inside the schedule): days after the weave starts that the first occurrence falls; 0 means the first day.
  - `recurrence` (object, optional inside the schedule, default daily):
    - `{"type": "daily"}`: every day
    - `{"type": "once"}`: exactly one time, on the first day
  - `end` (object, optional inside the schedule, default never):
    - `{"type": "never"}`: until the user stops it
    - `{"type": "after_days", "days": N}`: N (a positive integer) calendar days, counted from the thread's first occurrence
- `notifications` (array, optional, default `[]`): the reminders for this thread. Always provide at least one, or the thread never reminds.
  - `time` (string, optional, default `"08:00"`): 24-hour `HH:mm` in the user's local time.
  - `message` (string, optional, default `""`): the reminder text. Always provide a non-empty one: short, warm, second person.
  - `questions` (array, optional, default `[]`): reflective questions asked with the reminder; use 0 to 3.
    - `text` (string, required inside a question, non-empty): one open question specific to this practice.
  - `id` (string, optional): omit it; the app generates one.
- `id` (string, optional): omit it; the app generates one.

## Design guidance

- Use one thread per distinct practice.
- Give the first thread `"startOffsetDays": 0`. Stagger later threads only when it genuinely helps, e.g. a weekly review that starts six days in.
- Use `daily` for habits and `once` for one-off milestones or reviews.
- Use `after_days` for limited challenges (for example 7 or 30 days) and `never` for ongoing habits.
- Choose notification times that fit the activity: early morning for morning routines, later in the day for reflection.
- Questions should invite a short personal answer and be specific to the practice, e.g. "What is on your mind right now?".

## Example

```json
{
  "format": "lesson-loom",
  "version": 1,
  "weave": {
    "title": "Writing Habit",
    "description": "A 30-day weave to build a daily writing practice.",
    "threads": [
      {
        "title": "Morning pages",
        "instruction": "Write 3 pages by hand before checking any screens.",
        "schedule": {
          "startOffsetDays": 0,
          "recurrence": { "type": "daily" },
          "end": { "type": "after_days", "days": 30 }
        },
        "notifications": [
          {
            "time": "07:30",
            "message": "Time for your morning pages.",
            "questions": [
              { "text": "What is on your mind right now?" },
              { "text": "What do you want to finish today?" }
            ]
          }
        ]
      },
      {
        "title": "Weekly review",
        "instruction": "Review the week and pick one focus for next week.",
        "schedule": {
          "startOffsetDays": 6,
          "recurrence": { "type": "once" }
        },
        "notifications": [
          { "time": "18:00", "message": "Weekly review time." }
        ]
      }
    ]
  }
}
```

## Output rules

- The document must be valid JSON: double quotes, no trailing commas, no comments.
- Use only the fields listed above, with the exact names, types, and values.
- Do not invent fields (for example `weekdays`, `after_occurrences`, or
  `id` values); unknown or out-of-range values are rejected.

## Source of truth

When working inside the lesson_loom repo, the parser is the source of truth:
`lib/models/weave.dart` (`parseWeaveImport` and the model classes), with a
working example in `docs/sample-import.json`. If the specification above and
the parser disagree, trust the parser and update this skill.
