# Fennel UntilJapan: Open Architecture Specification (OpenSpec)

## 1. Core Philosophy

A "silent luxury" digital experience mapping `untiljapan.xyz` into a
locked-frame horizontal deck. The codebase is a factory: deterministic,
structured, machine-verifiable. The deck is a research toy for a thesis:
**UI = f(state), in Lua** — one VM, two hosts, every layer testable.

## 2. The 4-Layer CSS Matrix

Utility classes are never inline soup. Every component is a table of
four concerns, joined by `atoms/cx`:

1. **`:layout`** (The Skeleton) — flex, grid, positioning, sizing.
   _Example:_ `relative w-full h-full flex flex-col justify-center`
2. **`:aesthetic`** (The Skin) — typography, colors, borders, blends.
   _Example:_ `bg-base text-content font-serif tracking-widest`
3. **`:interactive`** (The Nerves) — hover, focus, transitions, cursor.
   _Example:_ `cursor-pointer hover:text-brand transition-colors duration-300`
4. **`:dynamic`** (The State — store driven)
   _Example:_ `(if active? "opacity-100" "opacity-50")`

```fennel
(fn cx [...] (table.concat (vim.tbl_filter #(not (= % "")) [...]) " "))
```

## 3. Data Flow & Store Architecture

`store.fnl` is a minimal re-frame. The app-db is a plain table:

```fennel
{:active-slide :music
 :newsletter {:status :idle :email ""}
 :audio {:playing? false :volume 0.6}
 :transition {:status :idle :from nil :to nil}}
```

- `reg-event` — pure `(fn [db event] db)`, or an effects map
  `{:db ... :fx [[fx-id arg]] :dispatch-later [[ms event]]}`.
- `reg-fx` — effects (host calls: theme class, audio engine, sound).
- `reg-sub` — pure selectors over db.
- `dispatch` — events as data tables; `dispatch-later` runs on the
  frame clock (`store.advance t`), so time is a test parameter.
- **The frame loop**: `core/pump t` — dt, due events, cursor tick,
  re-render if dirty, canvas paint, audio schedule. All motion uses one
  exponential-settle primitive from `deck.fnl` (R5), framerate-independent.

## 4. The Component Domain

1. **Atoms** (`atoms.fnl`): `cx`, `roman`, `ticks`, `cells`, icons.
2. **Molecules** (`molecules.fnl`): nav bar, progress, album card,
   newsletter form, review rail.
3. **Slides** (`slides/`):
   - `hero.fnl` — the masthead.
   - `music.fnl` — the catalogue (real / remixed).
   - `newsletter.fnl` — the transmission.
   - `visualizer.fnl` — the void (ASCII audio canvas).

## 5. Rendering: vdom + host protocol

`vdom.fnl` — `h` builds immutable vnode tables; `mount`/`patch` diff into
the host DOM (keyed children, props, style, listeners). The host is a
narrow JSON protocol (`host.fnl`): `host.invoke name args`; events arrive
as a JSON queue per pump; clocks are arguments. The test host is a fake
DOM in pure Lua (`fakedom.fnl`). The browser is an effect, not an
environment.

## 6. Layout & Constraints (the research engine)

`layout.fnl` — pure geometry, all solver-backed:

- `grid-12` — column geometry from frame + gutters (used by the deck).
- `solve-equalities` / `solve-bounds` — equality + bound resolution.
- `simplex` — a compact deterministic linear solver (Cassowary-lite).
- `chrome-rects` — solves the R2 no-overlap contract for the frame
  furniture (nav / counter / console / progress) at any viewport.
- `render-ascii` — projects solved rects to ASCII for tests and lab.

R2 is a solved system: `layout-test.fnl` asserts no overlap across a
swept viewport matrix, seeded and deterministic.

## 7. UnoCSS Configuration (Tokens)

`uno.config.js` is the single source of truth for Layer 2 (`:aesthetic`).
No hex literals in `.fnl`. Grade lives in `--c-accent` (mono = neutral fg,
chroma = violet pair); painters sample through `palette.fnl`.

## 8. Build Pipeline

- **Development:** `scripts/serve.mjs` (bundle rebuild on change) +
  `unocss --watch`.
- **Tests:** `node scripts/test.mjs` — Fennel compiles `specs/runner.fnl`
  with `--require-as-include`; Fengari executes in Node.
- **Production:** `npm run build` — UnoCSS + single-file Lua bundle
  loaded by `public/index.html` into Fengari.
