# Fennel UntilJapan — Developer & Reviewer Guide

This repository contains the source code for the **Fennel UntilJapan**
deck: the "silent luxury" experience of `untiljapan-remake`, re-made in
**Fennel** (a Lisp that compiles to **Lua**) and run on **Fengari** — a Lua
5.3 VM compiled to JS — in the browser and in the test runner.

The bet: a UI is a pure function of state, and Lua is the most testable
substrate for that claim. The entire render path is ordinary Lua: an
immutable vdom, a re-frame-shaped store, a constraint-based layout engine,
and one deterministic frame loop. The browser is an effect, not an
environment.

---

## Prerequisites

1. **Node.js** `18.x` or newer.
2. **Fennel** — `brew install fennel` (used only to compile `.fnl` → `.lua`
   at build/test time; the _runtime_ everywhere is Fengari, Lua 5.3).
3. No Java, no JVM, no React, no framework.

---

## Setup

```bash
npm install
```

---

## Daily Commands

| Purpose              | Command                           | Notes                                                                                        |
| :------------------- | :-------------------------------- | :------------------------------------------------------------------------------------------- |
| **Factory gate**     | `npm test`                        | `scripts/audit.mjs`: R1–R10 charter checks + unit suite on Fengari.                          |
| **Unit tests only**  | `npm run test:unit`               | Compiles `specs/runner.fnl` with `--require-as-include`, runs on Fengari in Node.            |
| **Dev server**       | `npm run dev`                     | Serves `public/`, compiles the bundle, rebuilds on `.fnl` change, spawns the UnoCSS watcher. |
| **CSS watcher**      | `npm run dev:css`                 | UnoCSS scans `.fnl` sources for utility classes → `public/uno.css`.                          |
| **Production build** | `npm run build`                   | UnoCSS + `scripts/build.mjs` (fennel → single-file Lua bundle).                              |
| **Lint / format**    | `npm run lint` / `npm run format` | ESLint + Prettier (JS/mjs/html/css/md/json).                                                 |

---

## Architecture

### One VM, two hosts

`src/untiljapan/**/*.fnl` is the single source of truth. It compiles to Lua
and runs on **Fengari** (Lua 5.3) in the browser; the same compiled bundle
runs in Node for tests. Determinism is structural: identical VM, identical
source, identical frame loop — only the host differs.

### The Host Protocol (`host.fnl`)

Lua never touches the browser directly. All effects flow through
`host.invoke(name, args)`:

- **Lua → JS**: a JSON-string bridge (`host_call`), plus binary-safe
  strings for pixel buffers (e.g. `putImageData`).
- **JS → Lua**: browser events are enqueued as a JSON array and delivered
  once per frame; `requestAnimationFrame` calls the Lua `pump(t)`; all
  clocks come in as arguments. The frame loop takes time as a parameter —
  tests call `pump(t)` themselves with fake time.
- **Tests** replace the host with `fakedom.fnl`: a DOM written in pure
  Lua tables. The deck runs headless against it; assertions inspect the
  DOM as data.

### The 4-Layer CSS Matrix

Every UI component separates class strings into four concerns, joined by
`atoms/cx`:

- `:layout` (skeleton: flex, grid, position, sizing)
- `:aesthetic` (skin: color, type, borders, blend modes)
- `:interactive` (nerves: hover, focus, transitions)
- `:dynamic` (state: classes toggled by store values)

UnoCSS scans the `.fnl` sources directly for utility classes; tokens live
in `uno.config.js` (the single source of truth for color/type).

### Store (`store.fnl`)

A minimal re-frame: `reg-event` (pure db → db, or effects map),
`reg-fx` (host effects), `reg-sub` (pure selectors), `dispatch-later`
scheduled against the frame clock. Events are data (`[:carousel/next]`).

### Rendering (`vdom.fnl`)

`h` returns immutable vnode tables; `mount`/`patch` diff against the host
DOM (keyed children, props, style, listeners). `vdom.to-string` serializes
a tree for golden tests.

### Layout & constraints (`layout.fnl`) — the research engine

Pure geometry: 12-column grid solver, a linear-constraint (Cassowary-lite)
solver, and a chrome-slot solver whose rects _are used_ to place the frame
furniture. R2 (no overlaps) is proven by tests, not promised. See
`THESIS.md`.

### Component hierarchy

- **Atoms** (`atoms.fnl`): `cx`, roman numerals, glyph ticks, icons.
- **Molecules** (`molecules.fnl`): nav, progress, album card, form, rail.
- **Slides** (`slides/`): `hero`, `music`, `newsletter`, `visualizer`.
- **Core** (`core.fnl`): the app vdom, the frame loop, the carousel state
  machine, chrome console, gesture handling.

---

## PR / Review Checklist

- [ ] `npm test` green — all R1–R10 gates PASS on the current commit.
- [ ] Styles conform to the 4-layer matrix (no inline class soup).
- [ ] New logic is pure Lua with a unit test; effects go through `host`.
- [ ] Layout claims are solver-backed: a rect that must not overlap
      another rect is asserted in `layout-test.fnl`.
- [ ] `npm run format` was run; files are fully formatted.
- [ ] Runtime sweep at 1440×900 and 390×844: reads as a spread, rail
      yields, cursor trails, transitions lock.
