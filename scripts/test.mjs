#!/usr/bin/env node
// ── test.mjs — the unit gate on Fengari ─────────────────────────
// One VM, two hosts: compiles the Fennel suite with require-as-include
// and executes it on the same Fengari (Lua 5.3) runtime the browser
// uses. The suite prints "N assertions, M failures, K errors." — the
// audit gate parses that line.
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs'
import { join, dirname } from 'node:path'
import { spawnSync } from 'node:child_process'
import { createRequire } from 'node:module'

const require = createRequire(import.meta.url)

const ROOT = process.cwd()
const ENTRY = 'src/untiljapan/specs/runner.fnl'
const OUT = 'target/test.lua'

function fennel() {
  const res = spawnSync(
    'fennel',
    [
      '--add-fennel-path',
      join(ROOT, 'src/?.fnl'),
      '--require-as-include',
      '--compile',
      join(ROOT, ENTRY),
    ],
    { cwd: ROOT, encoding: 'utf8' }
  )
  if (res.status !== 0) {
    console.error('fennel compile failed:\n' + (res.stderr || res.stdout))
    process.exit(1)
  }
  return res.stdout
}

function run(lua) {
  const { lua: L, lauxlib, lualib, to_luastring, to_jsstring } = require('fengari')
  const state = L.lua_newstate(null, null)
  lualib.luaL_openlibs(state)
  const code = to_luastring(lua)
  if (lauxlib.luaL_loadstring(state, code) !== 0 || L.lua_pcall(state, 0, 0, 0) !== 0) {
    process.stderr.write('test run failed: ' + to_jsstring(L.lua_tolstring(state, -1)) + '\n')
    process.exit(1)
  }
}

const dir = dirname(OUT)
if (!existsSync(dir)) mkdirSync(dir, { recursive: true })
const bundle = fennel()
writeFileSync(join(ROOT, OUT), bundle)
run(bundle)
console.log(`[test.mjs] suite executed on Fengari (${bundle.length} bytes of Lua)`)
