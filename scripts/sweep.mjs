#!/usr/bin/env node
// ── sweep.mjs — R2: chrome rects never overlap, at any viewport ──
// Compiles layout.fnl standalone and sweeps a viewport matrix
// through chrome-rects on Fengari. Feasible viewports must solve
// with zero overlaps and all rects inside the frame; infeasible ones
// must report {:ok false} (the CSS fallback path). Exit 0 on pass.
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'
import { createRequire } from 'node:module'

const require = createRequire(import.meta.url)
const ROOT = process.cwd()

const compile = spawnSync(
  'fennel',
  [
    '--add-fennel-path',
    join(ROOT, 'src/?.fnl'),
    '--require-as-include',
    '--compile',
    join(ROOT, 'src/untiljapan/specs/sweep.fnl'),
  ],
  { cwd: ROOT, encoding: 'utf8' }
)
if (compile.status !== 0) {
  console.error('sweep compile failed:\n' + (compile.stderr || compile.stdout))
  process.exit(1)
}

const { lua: L, lauxlib, lualib, to_luastring, to_jsstring } = require('fengari')
const state = L.lua_newstate(null, null)
lualib.luaL_openlibs(state)
const code = to_luastring(compile.stdout)
if (lauxlib.luaL_loadstring(state, code) !== 0 || L.lua_pcall(state, 0, 0, 0) !== 0) {
  process.stderr.write('sweep failed: ' + to_jsstring(L.lua_tolstring(state, -1)) + '\n')
  process.exit(1)
}
