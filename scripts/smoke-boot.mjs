// headless smoke of the browser boot path: main.lua on Fengari with
// the __host_call / __host_pump seam, exactly as boot.js wires it
import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
const require = createRequire(import.meta.url)
const { lua: L, lauxlib, lualib, to_luastring, to_jsstring } = require('fengari')

const state = lauxlib.luaL_newstate()
lualib.luaL_openlibs(state)

const calls = []
const ok = (data) => JSON.stringify({ ok: true, data })
const hostCall = (S) => {
  const name = to_jsstring(L.lua_tolstring(S, 1))
  const args = to_jsstring(L.lua_tolstring(S, 2))
  calls.push([name, args.length])
  let payload
  switch (name) {
    case 'class':
      payload = ok(null)
      break
    case 'accent':
      payload = ok('168, 85, 247')
      break
    case 'viewport':
      payload = ok({ w: 1440, h: 900, dpr: 2 })
      break
    case 'now':
      payload = ok(0.5)
      break
    case 'audio-spectrum':
      payload = ok(null)
      break
    default:
      payload = ok(true)
  }
  const out = to_luastring(payload)
  L.lua_pushlstring(S, out, out.byteLength)
  return 1
}
let pumped = false
const hostPump = (S) => {
  let ops
  if (!pumped) {
    ops = [
      ['pointer', { x: 60, y: 40, hover: false }],
      ['key', 'ArrowRight'],
    ]
    pumped = true
  } else ops = [['pointer', { x: 61, y: 41, hover: false }]]
  const out = to_luastring(JSON.stringify({ ok: true, ops }))
  L.lua_pushlstring(S, out, out.byteLength)
  return 1
}
L.lua_pushcfunction(state, hostCall)
L.lua_setglobal(state, to_luastring('__host_call'))
L.lua_pushcfunction(state, hostPump)
L.lua_setglobal(state, to_luastring('__host_pump'))

const src = readFileSync('public/js/compiled/main.lua', 'utf8')
if (lauxlib.luaL_loadstring(state, to_luastring(src)) !== 0)
  throw new Error('load: ' + to_jsstring(L.lua_tolstring(state, -1)))
if (L.lua_pcall(state, 0, 0, 0) !== 0)
  throw new Error('boot: ' + to_jsstring(L.lua_tolstring(state, -1)))

L.lua_getglobal(state, to_luastring('deck_pump'))
const isFn = L.lua_isfunction(state, -1)
L.lua_settop(state, 0)
if (!isFn) throw new Error('deck_pump missing')

const pump = (t) => {
  L.lua_getglobal(state, to_luastring('deck_pump'))
  L.lua_pushnumber(state, t)
  const rc = L.lua_pcall(state, 1, 0, 0)
  if (rc !== 0) {
    const msg = to_jsstring(L.lua_tolstring(state, -1))
    L.lua_settop(state, 0)
    throw new Error('pump ' + t + ': ' + msg)
  }
}
// rAF-rate frames (16ms), like the browser: the dt clamp must never trip
for (let i = 1; i <= 130; i++) pump(i * 0.016)

const names = calls.map((c) => c[0])
const seen = {}
for (const n of names) seen[n] = (seen[n] || 0) + 1
console.log('host-calls:', JSON.stringify(seen))
const required = ['class', 'canvas-texture', 'cursor', 'apply-ops']
for (const r of required) {
  if (!seen[r]) throw new Error('missing host op: ' + r)
}
console.log('OK — main.lua boots, deck_pump pumps, seam intact')
