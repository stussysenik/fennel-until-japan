# THESIS — Lua is Underrated for UI Programming

_The research brief behind Fennel UntilJapan._

## 1. The Claim

A user interface is a pure function of state: `UI = f(state)`. Every
framework from React to re-frame to SwiftUI pays lip service to this. Lua
is the substrate that makes it **literally true** — not a philosophy layered
over a hostile runtime, but the native shape of the language:

- **Tables are data.** A vnode, an app-db, a DOM node, a layout constraint,
  an event — all the same thing: a table. There is no impedance mismatch
  between "the model" and "the view"; there is only data and functions
  over data.
- **Functions are values.** Events, reducers, subscriptions, layout
  rules, easing primitives — values you can pass, compose, and _test in
  isolation_.
- **The runtime is tiny.** Lua 5.3 is ~30k lines of C. Fengari compiles
  that to JS. You can run _the same bytecode-equivalent VM_ in the browser
  and in a headless test process. One source of truth, one VM, two hosts.
  JavaScript's fundamental testing problem — "the DOM is a second
  language" — disappears: the test DOM is Lua data.
- **No framework tax.** React is a second UI language you must mock in
  tests (jsdom, act, render-hooks). The deck's render path is ~300 lines
  of Lua you can read, and its tests run against a fake DOM that is itself
  Lua data.

The bet: because of this, Lua enables a kind of frontend engineering that
is normally confined to game engines and embedded systems — **the
executable spec**. The deck's charter (R1–R10) is not aspirational: every
claim it makes is a function the test suite calls.

## 2. The Problems This Unlocks (the research agenda)

### 2.1 Rendering as a pure, diffable function

The vdom (`vdom.fnl`) is immutable data; `patch` is a pure function
(current, next) → mutations. Because both arguments are tables, the tests
can do what jsdom makes miserable:

- **Golden tests**: `vdom.to-string` renders the tree to a canonical
  string; snapshots are ordinary strings in the repo.
- **Idempotence**: `patch(v, v)` produces zero mutations.
- **Convergence**: mount-then-patch-to-final is indistinguishable from
  mount-final (asserted over fuzzed vnode pairs).
- **Determinism**: same state → byte-identical tree, every run.

### 2.2 Layout as constraint solving

CSS layout is the least-testable part of the web platform — the browser
owns the algorithm and exposes almost nothing. The research move:
**re-implement the layout we care about as constraints, solve them in Lua,
and let rendering be a projection of solved geometry.**

`layout.fnl` ships three layers:

1. `grid-12` — closed-form geometry (columns from frame + gutters).
2. `solve-equalities` / `solve-bounds` — Gaussian elimination + projection
   for the common "boxes must touch/align" algebra.
3. `simplex` — a compact, deterministic linear solver (Cassowary-lite):
   linear objective, linear inequalities, Bland's-rule pivoting so the
   result is _reproducible byte-for-byte_.

The deck's chrome frame is _actually laid out by this engine_: the
nav/counter/console/progress slots are constraints, solved per viewport,
projected into absolute rects. R2 ("no element overlaps another") stops
being a design wish and becomes a solved system the tests can prove —
across a swept matrix of viewports, with an ASCII projection of the solved
frame printed in the test output as visible proof.

This is the seed of a thesis for entire frameworks: **layout as a pure
function of (constraints, content) → geometry; rendering as projection;
tests as proof.** (Compare: Apple Auto Layout / Cassowary, Oracle's
GridBag, Kotlin's Row/Column — all constraint/measure-arrange systems,
none of them testable as plainly as a pure Lua function.)

### 2.3 The deterministic frame loop

The deck's entire runtime is `pump(t)`: time is an argument, not a global.
Tests drive the real loop with fake clocks and assert exact DOM states at
exact frames — a drag that _will_ become a slide transition in 750ms is
tested as "at t=749 nothing, at t=751 the transition machine enters
:switching", not "wait until done". Motion (R5) is one exponential-settle
primitive, so "two frames of dt equal one frame of 2dt" is a unit test.

### 2.4 State machines as enumerable tables

The carousel transition machine has no impossible states (R6) — proven by
enumerating every (state, event) pair the machine can reach, not by
sampling. The newsletter form, the audio engine, the grade/theme toggles:
each is a small state table that tests can exhaust.

### 2.5 Property testing with a seeded RNG

`specs/seed.fnl` — a tiny LCG. Seeds make property tests reproducible:
1000 viewports, 500 event streams, fuzzed vnode pairs — same seed, same
result, forever. In CI, a failure prints the seed; the run is replayable
to the byte.

### 2.6 The host as a seam, not a runtime

`host.fnl` reduces the browser to a JSON protocol: DOM ops, canvas
pixels, audio notes, clocks. The deck does not know it is in a browser.
The same code drives a fake DOM written in pure Lua. This is the "game
engine" pattern — the platform is an effect, and effects are the only
untested layer, because they are the only trivial layer.

## 3. What "Show, Don't Tell" means for research

The deck's copy law (R10) has a research analogue: **the tests show, the
code never narrates**. An ASCII-projected solved layout in a test run is
proof you can look at. A golden vdom string is proof you can diff. The
deck ships when R1–R10 report PASS — not when it feels ready.

## 4. Open questions / next research targets

1. **Strength-weighted constraints** (Cassowary's required/strong/weak):
   soft constraints that degrade gracefully when contradictory — does a
   priority-sorted simplex stay deterministic?
2. **Constraint compilation**: grid-12 as a _generated_ constraint set —
   can the deck's whole frame be one linear program?
3. **Glyph metrics without the browser**: a deterministic text-measure
   table that matches the canvas within a pixel — replacing
   `measureText` with a pure function.
4. **Reconciliation fuzzing**: random vnode forests, assert convergence +
   no-mutation invariants (the vdom test already seeds this).
5. **Reproducible audio**: the generative engine's chord schedule is pure
   Lua; capture it as a golden sequence and render it to a waveform in
   CI — "the sound, verified as data".
