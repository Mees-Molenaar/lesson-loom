/// Self-contained instructions for having an LLM author a Lesson Loom
/// import document.
///
/// The user copies this text into any LLM conversation, appends a
/// description of the practice they want, and pastes the LLM's JSON reply
/// back into the import screen.
///
/// Keep this in sync with [parseWeaveImport] in `models/weave.dart` — it is
/// the only format contract the LLM sees.
const String importInstructions = '''
Create a Lesson Loom import document.

Lesson Loom is a personal practice app. A weave is a plan of practice
threads: each thread runs on a schedule, and at set times the app sends a
notification reminding the user to practice, optionally with reflective
questions to answer.

I will describe the practice I want to build. Generate one JSON document
that I can paste into the Lesson Loom import screen to create it.

# Document structure (format "lesson-loom", version 1)

The document is a single JSON object with exactly this envelope:

{
  "format": "lesson-loom",
  "version": 1,
  "weave": { ... }
}

## weave
- "title" (string, required, non-empty): a short name for the practice, e.g. "Writing Habit".
- "description" (string, optional): one or two sentences describing the practice and how long it lasts.
- "threads" (array, required): at least one thread.
- "id" (string, optional): omit it; the app generates one.
- "status" (string, optional): omit it for new imports; imported weaves always start as drafts.
- "startDate" (string, optional, "yyyy-MM-dd"): omit it; the user picks the start date when activating the weave.

## thread
- "title" (string, required, non-empty): a short name for one practice, e.g. "Morning pages".
- "instruction" (string, optional, default ""): what the user should do when the reminder arrives. Always provide it: concrete and doable in 5 to 30 minutes.
- "schedule" (object, optional, default a daily schedule from day 0 with no end):
  - "startOffsetDays" (integer, required inside the schedule): days after the weave starts that the first occurrence falls; 0 means the first day.
  - "recurrence" (object, optional inside the schedule, default daily):
    - {"type": "daily"}: every day
    - {"type": "once"}: exactly one time, on the first day
  - "end" (object, optional inside the schedule, default never):
    - {"type": "never"}: until the user stops it
    - {"type": "after_days", "days": N}: N (a positive integer) calendar days, counted from the thread's first occurrence
- "notifications" (array, optional, default []): the reminders for this thread. Always provide at least one, or the thread never reminds.
  - "time" (string, optional, default "08:00"): 24-hour "HH:mm" in the user's local time.
  - "message" (string, optional, default ""): the reminder text. Always provide a non-empty one: short, warm, second person.
  - "questions" (array, optional, default []): reflective questions asked with the reminder; use 0 to 3.
    - "text" (string, required inside a question, non-empty): one open question specific to this practice.
  - "id" (string, optional): omit it; the app generates one.
- "id" (string, optional): omit it; the app generates one.

# Design guidance
- Use one thread per distinct practice.
- Give the first thread "startOffsetDays": 0. Stagger later threads only when it genuinely helps, e.g. a weekly review that starts six days in.
- Use "daily" for habits and "once" for one-off milestones or reviews.
- Use "after_days" for limited challenges (for example 7 or 30 days) and "never" for ongoing habits.
- Choose notification times that fit the activity: early morning for morning routines, later in the day for reflection.
- Questions should invite a short personal answer and be specific to the practice, e.g. "What is on your mind right now?".

# Example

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

# Output rules
- Reply with only the JSON document: no markdown code fences, no text before or after it.
- It must be valid JSON: double quotes, no trailing commas, no comments.
- Use only the fields listed above, with the exact names, types, and values.
''';
