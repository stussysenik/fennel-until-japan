#!/usr/bin/env node
// ── build.mjs — compile the deck to a single-file Lua bundle ────
// fennel --require-as-include inlines every required module into one
// Lua file; public/index.html boots Fengari and runs it. The browser
// and the tests execute the same bundle shape on the same VM.
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs'
import { join, dirname } from 'node:path'
import { spawnSync } from 'node:child_process'

const ROOT = process.cwd()
const ENTRY = 'src/untiljapan/core.fnl'
const OUT = 'public/js/compiled/main.lua'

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

const dir = dirname(OUT)
if (!existsSync(dir)) mkdirSync(dir, { recursive: true })
writeFileSync(join(ROOT, OUT), res.stdout)
console.log(`[build.mjs] ${ENTRY} -> ${OUT} (${res.stdout.length} bytes)`)
