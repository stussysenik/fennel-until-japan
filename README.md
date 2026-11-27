# Fennel UntilJapan

A browser deck authored in Fennel that renders the same pixels in Node during tests.

**Reviewed 2026-11-27** · 2026-08-05 → 2026-08-20 · 5 commits

- **What it is** — four-slide UntilJapan deck compiled to Lua and run on Fengari in browser and test runner
- **Focus** — treating the browser as an effect so layout and rendering can be asserted headlessly
- **Learning outcome** — building an immutable vdom, re-frame store and constraint solver in pure Lua
- **Innovation** — one frame loop takes time as a parameter, letting tests drive `pump(t)` with fake clocks
- **Build** — 15 days, 5 commits

## Screenshots / evidence

![About-to-Start card shipped in the deck](./public/starting-soon.png)

Image used by the newsletter slide's "About to Start" card.

## Run

```sh
npm install
npm test
npm run test:unit
npm run dev
npm run build
```

## Details

- R1–R10 charter gates run through `scripts/audit.mjs`; the four-layer CSS matrix is joined by `atoms/cx`
- `fakedom.fnl` is a DOM written in Lua tables, so tests inspect the rendered tree as data
