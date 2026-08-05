# FENNEL UNTILJAPAN — DECK SPECIFICATION & EVALUATION CHARTER

_Board of ideals · hard requirements · quantitative gates · factory protocol_

---

## 0. Preamble — reverse outcome

Assume the deck ships today. Nobody remembers the code; the artifact is all
that remains. The following are the checks that will be run against that
artifact, in this order, by machine where possible. A requirement without a
number is a wish. A number without a requirement is noise.

This charter is written in the third person because the committee is not a
person. It is a process.

---

## 1. Board of ideals

Each ideal has an originator. A design decision that cannot be traced to an
ideal is not a design decision.

| #    | Ideal                                                                                                                    | Originator     |
| ---- | ------------------------------------------------------------------------------------------------------------------------ | -------------- |
| I.   | **Silent luxury** — the deck whispers; it never performs.                                                                | The Originator |
| II.  | **Deterministic pixels** — every element occupies one defined cell or slot. Nothing is placed twice; nothing overlaps.   | The Committee  |
| III. | **Read, never scrolled** — each view is a complete editorial spread at rest.                                             | The Originator |
| IV.  | **Minimalist essentialism** — every string, class and effect has a stated purpose.                                       | The Committee  |
| V.   | **One system of motion** — a single clock, a single easing family, framerate-independent.                                | The Originator |
| VI.  | **The rail is outside the experience** — review machinery never renders over the art.                                    | The Committee  |
| VII. | **One VM, two hosts** — the same Lua source runs the browser and the tests; determinism is structural, not aspirational. | The Deck       |

## 2. Hard requirements

Columns: ID · statement · origin · metric · acceptance (reverse outcome).

### R1 — The frame is locked

**Statement.** The page occupies exactly 100vw × 100vh and never scrolls.
**Origin.** III.
**Metric.** `scrollHeight === innerHeight` at rest, desktop.
**Acceptance.** No scrollbar, no scroll-linked motion exists in source; the
word "scroll" appears in source only in this charter's context or denial.

### R2 — No element overlaps another

**Statement.** Within a slide, every element is a grid cell or a named slot.
Full-bleed absolute layers are limited to the documented backdrop stack.
The frame furniture (nav, counter, console, progress) is laid out by the
constraint engine in `layout.fnl`; its solved rects must not intersect at
any tested viewport.
**Origin.** II.
**Metric.** Every full-bleed `absolute inset-0` layer is declared by name in
`spec/manifest.json` (≤ 7: backdrop, gradient, duotone, noise, grid,
texture, tracking). `layout-test.fnl` sweeps a viewport matrix and asserts
`no-overlaps?` on the solved chrome rects.
**Acceptance.** `npm test` reports R2: PASS via the solver, plus a visual
sweep by the committee.

### R3 — Numerals are roman or glyph

**Statement.** Rendered copy contains no raw digits. Version strings and
compiler-emitted data are exempt and must be declared in the manifest.
**Origin.** IV, VII.
**Metric.** `violations = digit_strings − allowlisted`; gate requires 0.
**Acceptance.** `npm test` reports R3: PASS.

### R4 — The review rail is outside the experience

**Statement.** Closed, the rail contributes zero width to the frame. Open,
it is a flex sibling; the page yields width. It is never a layer over the
art.
**Origin.** VI.
**Metric.** Closed branch of the rail renders `fixed` (out of flow); open
branch renders `shrink-0` sibling. Static audit asserts both branches exist.
**Acceptance.** Committee opens and closes the rail on every slide; the art
never reflows, only yields.

### R5 — Motion is one deterministic system

**Statement.** All non-CSS motion derives from one exponential-settle
primitive: `pos += (target − pos)(1 − e^(−λ·dt))`. Two frames of dt must
equal one frame of 2dt (framerate independence).
**Origin.** V.
**Metric.** Unit test: `settle∘settle(dt) ≡ settle(2dt)` within 1e−9; λ fixed
per node.
**Acceptance.** `npm test` reports R5: PASS; cursor trail never "skips".

### R6 — The transition machine has no impossible states

**Statement.** Navigation is refused when not `:idle` or when the target is
the current slide; the neighbor index clamps to the deck bounds. The store
machine is enumerated over reachable (state, event) pairs; the frame clock
drives `dispatch-later` deterministically.
**Origin.** II, V.
**Metric.** Unit tests over `deck/can-navigate?`, `deck/neighbor-index`
(full table), and the store transition timeline.
**Acceptance.** `npm test` reports R6: PASS.

### R7 — The budget is accounted for

**Statement.** Source never crosses the budget without a recorded, dated
decision. Total cap 150,000 source lines; per-directory caps in the
manifest.
**Origin.** IV.
**Metric.** `audit` computes total + per-dir LOC, compares to caps, records
delta vs. previous run in `spec/wip.json`.
**Acceptance.** `npm test` reports R7: PASS with accounting table.

### R8 — The deck is resumable by machine

**Statement.** Factory state lives in `spec/wip.json`; every run records
per-requirement verdicts and the next action. A fresh agent can resume from
the file alone.
**Origin.** The Committee.
**Metric.** `wip.json` updated on every `npm test` run; resume field present.
**Acceptance.** `npm test` reports R8: PASS.

### R9 — The grade is one source of truth

**Statement.** Two named grades — `mono` (silent luxury, pure monochrome)
and `chroma` (psychedelic clean, accent `#a855f7` / `#7c3aed`) — render
with fidelity. The accent lives in `--c-accent`; no hardcoded accent hex
or rgb exists in source. Painters sample it through `untiljapan.palette`.
**Origin.** IV, VII.
**Metric.** Static scan: `251, 135, 94` / `fb875e` and like literals absent
from `src/`.
**Acceptance.** `npm test` reports R9: PASS; the rail's grade switch flips
the whole deck between the two states without reload.

### R10 — Show, don't tell

**Statement.** Rendered copy never explains the machine. Fake listings,
dictionary definitions, phonetic transcriptions, and self-describing status
labels are banned; titles, names, places and data readouts may BE the work.
**Origin.** IV, VII, The Originator.
**Metric.** Static scan of string literals in `src/`: `@quoted-source`
markers, `/ word /` phonetics, leading `LABEL: ` captions, and a banned-word
list (`compiler`, `llvm`, `assembly`, `ethnography`, `status`, …) — minus
declared exemptions in `manifest.json`.
**Acceptance.** `npm test` reports R10: PASS; the deck shows, never tells.

---

## 3. Evaluation protocol

The committee evaluates the deck the way a model is evaluated:

- **Unit (train)** — pure logic verified on Fengari in Node
  (`specs/mini-test.fnl` + `specs/runner.fnl`): roman numerals, glyph
  ticks, settle, deck state machine, layout solver, vdom patch.
- **Static audit (validate)** — source scanned by `scripts/audit.mjs`:
  LOC accounting, numeral-lean, rail invariants, frame lock, grade
  fidelity, show-don't-tell.
- **Runtime (test)** — manual committee sweep at 1440×900 and 390×844:
  reads as a spread, rail yields, cursor trails, transitions lock.

A feature that passes unit + static but fails runtime is demoted; the
runtime finding becomes a new requirement in section 2.

## 4. Factory protocol

- `npm test` → `node scripts/audit.mjs` (single gate, zero install).
- Audit runs the unit suite via `node scripts/test.mjs` — the same
  Fengari VM that renders the browser.
- Audit writes `spec/wip.json`: verdicts per requirement, totals, delta,
  and the next resume point.
- The budget is a hard gate: a cap breach fails R7 and the run stops
  before tests execute.
- Husky pre-commit runs the same gate via the `test` script.

---

_End of charter. The deck ships when R1–R10 all report PASS on the current
commit — not when it feels ready._
