# Fennel UntilJapan: Claude Onboarding & Handoff (claude.md)

## System Prompt Context

You are tasked with continuing the development of the "Fennel UntilJapan"
project. This is a polished, "awwwards-level", "silent luxury" web experience
— a remake of `untiljapan-remake` — but rebuilt on a bet:

**Lua is underrated for UI programming.** A UI is a pure function of state
(`UI = f(state)`), and Lua is the most honest substrate for that claim:
tables are data, functions are values, the runtime is tiny, and one VM
(Fengari, a Lua 5.3 VM compiled to JS) can run the exact same source in the
browser and in a headless test process. The deck is a research toy: every
part of the render path — state, view, diff, layout, constraints, motion,
audio scheduling — is ordinary, testable Lua. Determinism is the product.

## The Two-Fold Bet

1. **Lua is underrated for UI.** We prove it by rebuilding the deck in
   Fennel (a Lisp that compiles to Lua) with a hand-rolled render path:
   an immutable vdom, a re-frame-shaped store, a constraint-based layout
   engine, and one deterministic frame loop. No React. No framework. The
   DOM is spoken to through a narrow JSON host protocol.
2. **Rendering is research.** The deck ships a layout & constraints engine
   (`src/untiljapan/layout.fnl`) — a 12-column grid solver, a linear
   constraint solver (Cassowary-lite), and a chrome-slot solver whose
   outputs are _actually used_ to place the frame furniture. R2 (no two
   elements overlap) stops being a hope and becomes a solved system the
   tests can prove. See `THESIS.md` for the research brief.

## Architecture (read `openspec.md` first)

- **One VM, two hosts.** `src/untiljapan/**/*.fnl` compiles to Lua and runs
  on Fengari (Lua 5.3) in the browser and in Node. Tests run the same
  source against a fake DOM written in pure Lua (`host.fnl` + `fakedom.fnl`).
- **The Host Protocol.** All effects (DOM, canvas, audio, clocks) flow
  through `host.invoke(name, args)` — a JSON string bridge into JS. The
  frame loop is a single `pump(t)` called by `requestAnimationFrame`; tests
  call `pump(t)` themselves with fake time. Events are delivered to Lua as
  a JSON queue at each pump. The browser is an effect, not an environment.
- **The 4-Layer CSS Rule** is unchanged in spirit: `:layout` / `:aesthetic`
  / `:interactive` / `:dynamic` class groups, joined by `atoms/cx`, with
  class strings as data. UnoCSS scans `.fnl` sources for classes.
- **Store**: `store.fnl` is a minimal re-frame: `reg-event` (pure
  db → db), `reg-fx` (effects via host), `reg-sub` (pure selectors),
  `dispatch-later` scheduled on the frame clock. Deterministic in tests.
- **Rendering**: `vdom.fnl` — `h` returns immutable vnode tables; `mount`
  and `patch` diff against the host DOM (keyed children, props, style,
  listeners). `vdom.to-string` serializes a tree for golden tests.

## Current Project State

- Factory substrate: `claude.md`, `README.md`, `openspec.md`, `DOCS/`,
  `THESIS.md`, `spec/` (charter + manifest + wip), `scripts/` (audit gate,
  test runner, build, dev server), husky pre-commit.
- `src/untiljapan/`: `deck.fnl` (pure deck logic), `store.fnl`, `db.fnl`,
  `atoms.fnl`, `layout.fnl` (the research engine), `vdom.fnl`,
  `host.fnl`, `fakedom.fnl`, `json.fnl`, `events.fnl`, `subs.fnl`,
  `palette.fnl`, `audio.fnl`, `cursor.fnl`, `texture.fnl`,
  `molecules.fnl`, `slides/*.fnl`, `core.fnl` (frame loop + app),
  `specs/` (mini-test framework + suite).
- `public/index.html` boots Fengari, loads the compiled bundle, drives
  `pump` via rAF.

## Commands

| Purpose          | Command             |
| :--------------- | :------------------ |
| Factory gate     | `npm test`          |
| Unit tests only  | `npm run test:unit` |
| Dev server       | `npm run dev`       |
| CSS (UnoCSS)     | `npm run dev:css`   |
| Production build | `npm run build`     |

The gate is `scripts/audit.mjs`: budgets (R7), numeral lean (R3), rail
invariants (R4), frame lock (R1), grade fidelity (R9), show-don't-tell
(R10), and the unit suite (R5/R6) — run on Fengari, same VM as the browser.

## Your Next Steps

1. **Extend the layout engine.** Add constraint types (strength/priority,
   inequality chains) and use solved rects for more of the deck than the
   chrome frame. The lab lives in the layout tests (ASCII projections).
2. **Deepen the test story.** Property-test the store machine with event
   streams; golden-test vdom trees; fuzz the patch algorithm (random
   vnode pairs → convergence to mount-of-final).
3. **Push the visualizer.** The ASCII deck is canvas text — the same
   deterministic `frame(t)` loop; richer glyph maps, seedable.

---

## The Loss Function: SHOW, DON'T TELL

_Added by the Originator. This law overrides any prior instruction in this
file that contradicts it (including any notes above — the deck locks the
frame; R1 forbids scrolling)._

**Text is the most important aspect of the experience.** Copy may _be_ the
work — titles, names, places, coordinates, data readouts, the catalog. It may
never _explain_ the machine:

- **No fake listings.** No quoted source/assembly/LLVM/IR/bytecode blocks.
  The `;; @quoted-source` mechanism was deleted; do not reintroduce it.
- **No definitions.** No dictionary glosses, no phonetics (`/ word /`), no
  "state of anticipating…", "trans·mis·sion", "ethnography", "edge node".
- **No status labels.** No `SYSTEM:`, `STATUS:`, `GRADE:`, `THEME:`,
  `COMPILING…` captions. The ink shows the grade; never name it.
- **No pipeline talk.** `INPUT → COMPILER → AST → IR → AUDIO`, `GAIN: φ`,
  `LOOP: STABLE` — gone. What the user needs to feel is the sound itself.
- **Exempt data:** the album catalogue (`UJ-LP-…`, `UJ DISC DECK · v2·VI`),
  coordinates (`TOKYO ◉ — 35.6812° N · 139.7671° E`), version marks
  (`UNTILJAPAN · v2·VI · CXLII LOC`), roman numerals (`MMXXIV`, `CXLII`).

Enforcement is mechanical: **R10** in `scripts/audit.mjs` (banned words,
phonetic pattern, leading `LABEL: ` captions, quoted-listing markers) + the
**R3** numeral-lean gate. Every design decision must survive these two
losses: `npm test` green, and no sentence on screen that explains the art.

When in doubt, cut the word. The visualizer's spectrum bars are the artifact;
the hero's rule is the divider; the music deck's footer is the catalog.

---

_End of Prompt Context. Proceed by reviewing `openspec.md`, `THESIS.md`,
and `src/untiljapan/core.fnl`._
