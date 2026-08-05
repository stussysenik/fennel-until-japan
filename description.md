# Fennel UntilJapan

A silent luxury digital experience — the `untiljapan` deck, re-made in
Fennel/Lua as a research artifact.

## The Bet

Lua is underrated for UI programming: a UI is `f(state)`, and Lua makes
that literal. One VM (Fengari, Lua 5.3) runs the exact same source in the
browser and in a headless test process. The deck ships a hand-rolled render
path — vdom, store, frame loop, constraint-based layout — all testable Lua,
with the browser reduced to an effect behind a JSON host protocol.

## Stack

Fennel → Lua → Fengari (browser) / Node (tests) · UnoCSS · zero UI
frameworks.

## Status

- Factory substrate in place (charter, manifest, audit gate, husky).
- Full deck: hero, catalog, transmission, the void — carousel state
  machine, chrome console, cursor memory, grain texture, generative
  ambient engine, ASCII visualizer.
- Layout & constraints engine integrated into the frame chrome.

## Roadmap

- Deepen the layout engine (strength-weighted constraints, chains).
- Property-test the store machine and the vdom patch algorithm.
- Publish the thesis (see `THESIS.md`).
