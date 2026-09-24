# Running the pi-subagents test workflow on a local Qwen model

This document records the complete setup needed to run the Lesson Loom
integration-test workflow (baseline → scout → sequential workers → verify,
all via inline `workflowScript` in `pi-subagents`) entirely on the local
**Qwen3.8-27B** GGUF model served by llama.cpp.

It was distilled from eleven workflow relaunches, each of which fixed one
root-cause failure. The failure-mode table near the end is the shortest path
to a working setup — read it first if you are re-running this elsewhere.

## 1. Prerequisites

| Piece | What it is |
|---|---|
| `@earendil-works/pi-coding-agent` | Pi, the coding-agent harness (installed via npm). |
| `pi-subagents` extension | Provides `subagent`, `subagent_wait`, async `workflowScript` runs, missions, and built-in agents (`delegate`, `scout`, `worker`). |
| llama.cpp server | Single-model `llama-server` on a LAN machine (see below). |
| Android emulator | Pixel API 34, running as `emulator-5554`. See `AGENTS.md` for launch/wait commands. |
| Flutter/Dart SDK | Must be able to run `flutter test` against the emulator. |

### 1.1 The llama.cpp server (actual deployment)

The server runs on a separate LAN machine (`192.168.1.78`), single-model
mode (not router mode), with MTP speculative decoding:

```bash
llama-server \
  --host 127.0.0.1 \
  --jinja \
  --port 43787 \
  --spec-draft-n-max 2 \
  --draft-p-min 0 \
  --spec-type draft-mtp \
  --alias unsloth/Qwen3.8-27B-GGUF:Q5_K_XL \
  --ctx-size 126000 \
  --hf-repo unsloth/Qwen3.8-27B-GGUF:Q5_K_XL
```

Port `43787` is mapped to `8080`, so Pi reaches the OpenAI-compatible API at:

```
http://192.168.1.78:8080/v1
```

The resulting model id in Pi's registry is:

```
llama.cpp/unsloth/Qwen3.8-27B-GGUF:Q5_K_XL
```

Key flags:

- `--jinja` — required for the chat template and tool calling. **Side
  effect: it activates Qwen3's thinking mode by default** (see §2 — this is
  the single biggest gotcha).
- `--alias` — makes the registry id match the `owner/repo:quant` shape Pi's
  llama.cpp provider expects.
- `--spec-type draft-mtp` / `--spec-draft-n-max 2` — speculative decoding
  for throughput; a 27B Q5 model without it is too slow for hour-scale
  worker sessions.
- `--ctx-size 126000` — long context so multi-file tasks and full test
  output fit without truncation.

The official Pi docs (`docs/llama-cpp.md` in the pi package) describe the
router-mode setup (`--models-dir`, `/llama`, `/login llama.cpp`); a
single-model server with `--alias` + `--hf-repo` works the same way from
Pi's perspective — configure the provider base URL to the `/v1` endpoint.

### 1.2 Pointing Pi at the provider

Either `/login llama.cpp` with URL `http://192.168.1.78:8080/v1`, or the
environment equivalent:

```bash
export LLAMA_BASE_URL=http://192.168.1.78:8080/v1   # (no API key on this deployment)
pi
```

Then select the model with `/model` → `llama.cpp/unsloth/Qwen3.8-27B-GGUF:Q5_K_XL`.
All subagent children inherit the session model unless an agent file sets a
`model:` field (we deliberately do not — see §3).

## 2. The Qwen3 thinking-mode gotcha (most important)

Qwen3.8-27B is a *thinking* model: with `--jinja`, its chat template inserts
a thinking block before every response. Pi's llama.cpp provider declares
`supportsReasoningEffort: false`, so there is **no API-level way to disable
thinking** (`thinking:` frontmatter, `reasoning_effort`, etc. cannot reach
the model).

Symptoms when unhandled: each assistant turn generates 10k–40k tokens of
hidden thinking *before* doing any work. A test-runner that should take
10 minutes burns the whole 30-minute default timeout just "thinking", and a
worker spends hours re-reading files while thinking bursts eat the budget.

**Fix (only effective one): prepend `/no_think` to the very start of every
child task prompt** (the user message). This is Qwen3's documented
prompt-level thinking kill-switch. It was verified directly against the
server before being adopted. Every prompt in the workflow — runner, scout,
worker, and the retry nudge — starts with `/no_think `.

Rule of thumb: any prompt sent to a Qwen3 model through this provider must
start with `/no_think ` unless thinking is explicitly wanted.

## 3. Project-scoped agent definitions (`.pi/agents/`)

Built-in agents (`delegate`, `scout`, `worker`) cannot be modified. Pi
discovers same-named agents in project scope (`.pi/agents/**/*.md`) and they
**override** the built-ins (precedence: project > user > package > built-in).

Three files exist for this project — commit them; they are required:

```
.pi/agents/test-runner.md      # read-only integration-test runner
.pi/agents/failure-analyst.md  # read-only failure analysis → task list
.pi/agents/worker.md           # shadow of the built-in worker
```

### 3.1 Frontmatter that matters (and why)

| Field | test-runner | failure-analyst | worker | Reason |
|---|---|---|---|---|
| `timeoutMs` | `5400000` (90m) | `5400000` (90m) | `10800000` (3h) | **The per-run `timeoutMs` option in `runs.run()` is ignored by the workflow runtime.** The effective timeout is the agent's frontmatter `timeoutMs` (else the 30-min default). This was confirmed in `pi-subagents` source (`async-execution.ts`: `timeoutMs: a.defaultTimeoutMs ?? DEFAULT_ASYNC_TIMEOUT_MS`). |
| `completionGuard` | `false` | `false` | `false` | Also **frontmatter-only**, not a per-run option. Read-only agents must never trip the "implementation task made no edits" guard. The worker needs it off too so a legitimate "no changes needed" (verified by tests) is not failed as a no-op. |
| `acceptanceRole` | `read-only` | `read-only` | *(default: implementation)* | Keeps the acceptance gate from misclassifying read-only runs as implementation tasks. |
| `tools` | `read,grep,find,ls,bash` | `read,grep,find,ls` | full set incl. `edit,write,bash,contact_supervisor` | Scoping: the analyst cannot even run shell commands. |
| `systemPromptMode: replace` | ✔ | ✔ | ✔ | Replaces the built-in system prompt with the project-specific one. |
| `inheritProjectContext: true` | ✔ | ✔ | ✔ | Children still see `AGENTS.md`. |
| `inheritSkills: false` | ✔ | ✔ | ✔ | Smaller, more predictable context for the local model. |
| `thinking` | **omitted** | **omitted** | **omitted** | Omit for local llama.cpp compatibility (thinking cannot be controlled anyway; see §2). |
| `model` | **omitted** | **omitted** | **omitted** | Omit to inherit the session model (the Qwen). Avoids model-resolution issues with the local provider. |

Worker-shadow specifics (vs the built-in `worker`): `defaultContext: fork`
omitted (workflow children get fresh context and the prompt is
self-contained), `defaultReads` omitted (`context.md`/`plan.md` don't exist
here), `defaultProgress: true` (avoid repo pollution from progress files).

### 3.2 Agent prompt bodies

- **test-runner**: runs exactly the commands given, never edits files, never
  stops/kills the emulator, lets slow commands run to completion, submits the
  report via the `structured_output` tool (final message only as fallback).
- **failure-analyst**: reads ≤ ~10 files total, then stops reading and
  produces the ordered task list; plans fixes to the APP, never the tests;
  tasks sized at ≤ ~4 files each.
- **worker**: single writer, minimal edits, read-once discipline,
  `contact_supervisor` escalation for unapproved decisions (the supervisor
  channel is how scope questions get answered mid-run).

## 4. The inline `workflowScript` contract

The orchestration is **not** a file on disk — it is passed inline as the
`workflowScript` string of one `subagent` call with `async: true`. Hard
constraints learned the hard way:

### 4.1 Script portability (linter-enforced)

- **No nested `async function` declarations, no `async () =>` arrows, and no
  async IIFEs** — the portability linter (`walkWorkflowAst`) rejects them
  with "nested async functions".
- Sequential logic, including retries, must be **plain top-level `await`
  sequences**:

  ```js
  let r = extractReport(await runs.run("step-a1", {...}));
  if (!r) r = extractReport(await runs.run("step-a2", {...})); // retry
  ```
- Synchronous `function` declarations and sync arrow callbacks are fine.
- The script must be **compact enough to fit in one assistant tool call** —
  one early retry died because the script was truncated mid-tool-call. Keep
  prompt strings tight; the whole working script is ~4–5 KB.

### 4.2 Structured output contract

When `outputSchema` is set on a `runs.run()`, the runtime **requires the
child to call the `structured_output` tool**; a run that only prints JSON as
text fails with `Missing structured_output call`.

- Prompts must say: *call the `structured_output` tool with the JSON object
  as its `value` argument* — never "your final message must be ONLY the JSON
  object" (that phrasing pushes small models to text-only output and fails
  the check).
- Give small models an **explicit fill-in JSON template** in the prompt, not
  just an abstract schema.
- Read results defensively: `res.structuredOutput` first (the validated
  value), fall back to parsing `res.output` (final message text) with a
  loose JSON extractor. A run counts as failed only if **both** yield no
  parseable report. One automatic retry with a nudge before giving up.
- Avoid nullable unions in schemas where possible; a sentinel value is more
  reliable for small models than `"firstFailure": null`.

### 4.3 Per-run options that are (not) respected

| Option | Respected? | Notes |
|---|---|---|
| `timeoutMs` on `runs.run()` | **No** | Use agent frontmatter `timeoutMs` (§3.1). |
| `completionGuard` on `runs.run()` | **No** | Frontmatter-only. |
| `acceptance: false` on `runs.run()` | **Yes** | Use it for read-only runs *and* (since retry 11) worker runs — see §4.4. |
| `outputSchema` | **Yes** | Triggers the `structured_output` requirement. |
| `control: { needsAttentionAfterMs }` | **Yes** | 300000 ms used here so a stuck child raises attention within 5 min instead of at the default. |
| `agent`, `task`, `key` (step name) | **Yes** | Step names like `r1-worker-2` appear in run status. |

### 4.4 Acceptance: off for everyone here

`acceptance: false` is set on **all** child runs:

- Read-only runs: otherwise the acceptance gate misclassifies them as
  implementation tasks and fails "no edits".
- Worker runs: the acceptance *report parser* rejected a fully verified,
  green worker (retry 10, worker 4) because the local model improvised a
  report format with unsupported fields. Since the workflow's **verify step
  is the real gate** (full-suite rerun after each round), per-worker
  acceptance added only flaky failure modes. Pair with a worker-prompt rule:
  *final message is a short plain-text summary — no "acceptance report"
  section, table, or JSON.*

## 5. Workflow design for Lesson Loom

```
baseline (test-runner: home → weaves → history, stop on first failing suite)
└─ round 1..10:
   ├─ no-progress check: same suiteFile::testName as end of PREVIOUS round → stop
   ├─ scout (failure-analyst): ordered task list, ≤ 6 tasks/round
   ├─ workers (fresh worker per task, strictly sequential, same checkout)
   └─ verify (test-runner: full ordered rerun)
stop when: all suites green | 10 rounds | no-progress | no parseable reports
```

Rules encoded in prompts (matching `AGENTS.md`):

- Suite order is fixed: `home`, `weaves`, `history`; stop at the first
  failing suite.
- `integration_test/` (and `test/`) is the **frozen spec** — workers must
  never modify it; tasks fix the app.
- After Dart changes: `dart format lib test integration_test` and
  `flutter analyze` must both be clean.
- Rerun the **entire containing** integration-test file (tests share state),
  never a single test.
- Emulator `emulator-5554` must never be stopped/killed/recreated.
- Each task: one cohesive change, ≤ ~4 files, verbatim test keys copied into
  the instructions, and the exact validation command named.

**No-progress semantics (bug fixed twice, get this right):** record the
failure signature `suiteFile::testName` at the *start* of each round (after
checking the incoming report); stop only when the signature at the top of
the *next* round equals the previous round's — i.e., one full worker round
produced no change in the first failure. Comparing a verify report against
itself (or the baseline against itself) is the classic mistake.

### Supervisor/intercom pattern

Workers escalate scope questions via `contact_supervisor`
(`reason: "need_decision"`) and stay detached waiting for a reply. The
supervisor (main session) inspects the failing tests, decides (e.g. "implement
b and c now, defer a to next worker, these files are out of scope"), replies
via the supervisor channel, then blocks with
`subagent_wait({ id: "<run-id>" })`. Never resume or replace a detached
child with a pending supervisor request.

## 6. Prompt patterns that make a 27B local model reliable

All of these are in the working script and are load-bearing:

1. `/no_think ` first (§2).
2. **Role + repo + device in one sentence up front** ("read-only test runner
   for Lesson Loom in the current working directory; emulator is
   `emulator-5554`, never stop it").
3. **Exact commands verbatim**, numbered, with the stop-on-failure rule.
4. **Fill-in JSON templates** for structured output (§4.2).
5. **Read budgets**: "Read at most about 10 files total, then stop reading
   and implement immediately; do not re-read files you already read."
   Without this, workers spent entire timeouts in an investigation phase.
6. **No-op rule** (worker): if the task is already satisfied, verify with the
   test command and report "no changes needed" with evidence — don't
   fabricate pointless edits (pairs with `completionGuard: false`).
7. **Plain-text final message** (worker), explicitly banning
   acceptance-report sections/tables/JSON (§4.4).
8. **Frozen-spec rule repeated in every planning/implementation prompt.**
9. Keep one concern per run: the runner only runs+reports; the scout only
   plans; each worker implements exactly one task.

## 7. Failure-mode log (retries 1 → 11)

Each relaunch fixed exactly one root cause. If you're setting this up
fresh, §1–§6 already avoid all of these; the table is the audit trail.

| # | Symptom | Root cause | Fix |
|---|---|---|---|
| 1 | Read-only delegate failed: "completed without making edits for an implementation task" | Acceptance logic misclassified a read-only run as an implementation task | `acceptance: false` for read-only runs; `acceptanceRole: read-only` agents |
| 2 | Same guard failure persisted | `completionGuard` is **agent frontmatter**, not a per-run option | Project-scope `.pi/agents/test-runner.md`, `failure-analyst.md` with `completionGuard: false` |
| 3 | Script rejected at validation: "nested async functions" | Portability linter rejects nested `async function`/`async () =>` | Top-level `await` sequences + synchronous helpers only |
| 4 | Workflow aborted immediately with `no-progress` | No-progress logic compared the baseline against itself (and later a verify report against itself) | Record the signature at the *start* of each round; compare across a full worker round |
| 5 | `Missing structured_output call` on read-only runs | With `outputSchema` set, the runtime requires the `structured_output` *tool call*; prompts said "print JSON as final message" | Prompts instruct the tool call with a JSON template; read `res.structuredOutput` with `res.output` fallback |
| 6 | Scout timed out at 30 min (default) | Per-run `timeoutMs` is **ignored** for workflow children; effective timeout is agent frontmatter | `timeoutMs` moved to agent frontmatter (90m read-only, 3h worker); project-scope `worker.md` shadow of the built-in; script compacted to fit one tool call |
| 7 | Scout timed out at 90 min, zero useful output | Qwen3 thinking mode: 40k-token thinking blocks per turn under `--jinja`; provider has no `reasoning_effort` | `/no_think` prepended to every child prompt (verified against the server first) |
| 8 | Worker 4 timed out at 90 min | Excessive reading phase + thinking bursts on a hard task | Worker timeout raised to 3h; read budget in worker prompt; (separately) async-IIFE retry patterns replaced with top-level awaits |
| 9 | Worker failed completion guard after legitimately doing nothing | Guard fired on a verified "no changes needed" outcome | `completionGuard: false` in `worker.md` + explicit no-op rule in the prompt |
| 10 | Aborted with `no-progress` despite real progress | Same script bug class as #4 surfaced differently (baseline self-compare) | Minimal fix: move the `prev` assignment to the start of the round |
| 11 | Worker 4 did correct, verified, green work (exit 0) but run failed `acceptance: rejected`; detached continuation then not persisted (`unsupported-continuation`) | Acceptance report parser rejected the local model's improvised report format (unsupported fields); replay would have re-run the worker with the same failure class | `acceptance: false` on worker runs + plain-text-final-message rule; launched a fresh run instead of resuming (resume would replay old prompts) → **all 30 tests green** |

## 8. Operational notes

- **Launch**: one `subagent` call, `workflowScript` inline, `async: true`,
  `mission: { title, objective, labels }` (title **or** summary, never both).
  The parent returns control and is woken by Pi on completion/attention —
  no polling or sleeping.
- **Status**: `subagent({ action: "status", id: "<run-id>" })`; per-child
  sessions/transcripts/artifacts land under
  `~/.pi/agent/sessions/<project-dir-hash>/` (session jsonl, `_output.md`,
  `_transcript.jsonl`, `_meta.json` per child).
- **Attention signals**: a "no activity for 60s" attention on a local-model
  child is usually benign (long generation). Inspect the transcript first;
  don't steer/interrupt a child that is still generating and inside its
  timeout.
- **Stale notifications**: failure events for superseded runs can arrive
  late after a relaunch — match the run id before diagnosing.
- **Typical round timing on this hardware** (27B Q5 + MTP, LAN): baseline
  full-suite ~5–10 min, scout ~5–15 min, worker 20–50 min per task, verify
  ~10–15 min.
- **Final state achieved**: home 6/6, weaves 11/11, history 13/13 (30/30),
  `dart format` clean, `flutter analyze` clean, unit tests 24/24,
  `integration_test/` untouched.

## 9. Re-run checklist

1. `curl http://192.168.1.78:8080/v1/models` — server up, model loaded.
2. Emulator up: `adb wait-for-device` + `sys.boot_completed == 1`,
   `flutter devices` shows `emulator-5554` (see `AGENTS.md`).
3. `/model` → `llama.cpp/unsloth/Qwen3.8-27B-GGUF:Q5_K_XL`.
4. `.pi/agents/{test-runner,failure-analyst,worker}.md` present and committed.
5. Build the workflow script per §4–§6 (all `/no_think` prefixes, JSON
   templates, read budgets, top-level awaits only, `acceptance: false`
   everywhere, frontmatter timeouts).
6. Launch async with a mission title; let Pi wake you on completion.
