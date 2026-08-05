// ── boot.js — the browser half of the host protocol ──────────────
// One VM, two hosts: the compiled Lua bundle (js/compiled/main.lua)
// runs on Fengari; this file is the JS host it talks to. Everything
// crosses the seam as JSON strings through __host_call / __host_pump,
// except the grain buffer, which is a raw byte string (__host_texture).
// The browser is an effect, not an environment.
(function () {
  'use strict'

  const fengari = globalThis.fengari
  if (!fengari) throw new Error('fengari-web missing')

  const { lua: L, lauxlib, lualib, to_luastring, to_jsstring } = fengari
  const app = document.getElementById('app')
  const SVG_NS = 'http://www.w3.org/2000/svg'
  const SVG_TAGS = new Set(['svg', 'path', 'rect', 'circle', 'line', 'g', 'text', 'polygon'])

  // ── event queue: JS events flow to Lua once per frame ──────────
  const queue = []
  const drain = () => queue.splice(0, queue.length)

  // ── vdom patch applier ─────────────────────────────────────────
  const listeners = new WeakMap()

  function buildNode(node) {
    if (node == null) return null
    if (typeof node === 'string' || node.tag === 'text' || node.tag === ':text') {
      return document.createTextNode(typeof node === 'string' ? node : String(node.text ?? ''))
    }
    const tag = String(node.tag)
    const el = SVG_TAGS.has(tag)
      ? document.createElementNS(SVG_NS, tag)
      : document.createElement(tag)
    const attrs = (node.props && node.props.attrs) || {}
    for (const [k, v] of Object.entries(attrs)) {
      if (k === 'value') el.value = String(v)
      else if (k === 'checked') el.checked = Boolean(v)
      else el.setAttribute(k, String(v))
    }
    if (node.props && node.props.style) el.style.cssText = node.props.style
    if (node.props && node.props.on) listeners.set(el, node.props.on)
    for (const c of node.children || []) {
      const n = buildNode(c)
      if (n) el.appendChild(n)
    }
    return el
  }

  function resolvePath(path) {
    let el = app
    for (const i of path) {
      if (!el || el.nodeType !== 1) return null
      el = el.childNodes[i - 1]
    }
    return el
  }

  function applyOp(op) {
    const parent = op.path && op.path.length ? resolvePath(op.path) : app
    if (op.path && op.path.length && !parent) return
    switch (op.op) {
      case 'insert': {
        const node = buildNode(op.node)
        if (!node) return
        const ref = parent.childNodes[op.index - 1]
        if (ref) parent.insertBefore(node, ref)
        else parent.appendChild(node)
        break
      }
      case 'remove': {
        const el = parent.childNodes[op.index - 1]
        if (el) parent.removeChild(el)
        break
      }
      case 'replace': {
        const node = buildNode(op.node)
        if (!node) return
        const old = parent.childNodes[op.index - 1]
        if (old) parent.replaceChild(node, old)
        else parent.appendChild(node)
        break
      }
      case 'set-attrs': {
        const el = resolvePath(op.path)
        if (!el || el.nodeType !== 1) return
        for (const [k, v] of Object.entries(op.attrs || {})) {
          if (k === 'value') el.value = String(v)
          else if (k === 'checked') el.checked = Boolean(v)
          else el.setAttribute(k, String(v))
        }
        break
      }
      case 'set-style': {
        const el = resolvePath(op.path)
        if (el) el.style.cssText = op.style || ''
        break
      }
      case 'set-text': {
        const el = resolvePath(op.path)
        if (!el) return
        if (el.nodeType === 3) el.nodeValue = String(op.text)
        else el.textContent = String(op.text)
        break
      }
    }
  }

  // ── event delegation: listeners ride on vnode props.on ─────────
  function sendUi(eventId, args) {
    queue.push(['ui', [eventId, ...args]])
  }
  function specOf(h) {
    return {
      id: Array.isArray(h) ? h[0] : h,
      args: Array.isArray(h) ? h.slice(1) : [],
    }
  }
  function walkHandlers(target, type) {
    for (let el = target; el && el !== app.parentElement; el = el.parentElement) {
      const h = listeners.get(el)
      if (h && h[type]) return { el, spec: specOf(h[type]) }
    }
    return null
  }

  app.addEventListener('click', (e) => {
    const anchor = e.target.closest && e.target.closest('a')
    if (anchor) e.preventDefault()
    const hit = walkHandlers(e.target, 'click')
    if (hit) sendUi(hit.spec.id, hit.spec.args)
  })

  app.addEventListener('submit', (e) => {
    e.preventDefault()
    const hit = walkHandlers(e.target, 'submit')
    if (hit) sendUi(hit.spec.id, hit.spec.args)
  })

  app.addEventListener('change', (e) => {
    const t = e.target
    const hit = walkHandlers(t, 'change')
    if (hit) sendUi(hit.spec.id, [...hit.spec.args, t.value !== undefined ? String(t.value) : ''])
  })

  // ── pointer / wheel / keys / resize / touch ────────────────────
  const pointer = { x: 0, y: 0, hover: false }
  window.addEventListener('pointermove', (e) => {
    pointer.x = e.clientX
    pointer.y = e.clientY
    const el = document.elementFromPoint(e.clientX, e.clientY)
    pointer.hover = !!(el && el.closest && el.closest('[data-cursor]'))
  })

  window.addEventListener(
    'wheel',
    (e) => {
      e.preventDefault()
      queue.push(['wheel', e.deltaY > 0 ? 1 : -1])
    },
    { passive: false }
  )

  window.addEventListener('keydown', (e) => {
    const t = e.target
    if (t && (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA')) return
    if (e.key === 'ArrowRight' || e.key === 'ArrowLeft' || e.key === ' ') {
      e.preventDefault()
      queue.push(['key', e.key])
    }
  })

  let resizeTimer = null
  window.addEventListener(
    'resize',
    () => {
      clearTimeout(resizeTimer)
      resizeTimer = setTimeout(() => {
        queue.push(['resize', { w: window.innerWidth, h: window.innerHeight, dpr: window.devicePixelRatio || 1 }])
      }, 150)
    },
    { passive: true }
  )

  let touchStartX = null
  window.addEventListener(
    'touchstart',
    (e) => {
      touchStartX = e.touches[0].clientX
    },
    { passive: true }
  )
  window.addEventListener(
    'touchend',
    (e) => {
      if (touchStartX === null) return
      const dx = e.changedTouches[0].clientX - touchStartX
      touchStartX = null
      if (Math.abs(dx) > 40) queue.push(['wheel', dx < 0 ? 1 : -1])
    },
    { passive: true }
  )

  // ── canvas: grain + void ───────────────────────────────────────
  const grain = { canvas: null, ctx: null }
  function ensureGrain() {
    if (grain.ctx) return
    grain.canvas = document.querySelector('[data-canvas="grain"]')
    if (!grain.canvas) return
    grain.canvas.width = 256
    grain.canvas.height = 144
    grain.canvas.style.imageRendering = 'pixelated'
    grain.ctx = grain.canvas.getContext('2d')
  }

  function blitTexture(bytes) {
    ensureGrain()
    if (!grain.ctx) return
    const img = new ImageData(
      new Uint8ClampedArray(bytes.buffer, bytes.byteOffset, bytes.byteLength),
      256,
      144
    )
    grain.ctx.putImageData(img, 0, 0)
  }

  const CHAR_W = 7.2 // mirrors layout.fnl mono-font metrics
  let voidCtx = null
  function paintVisualizer(f) {
    const canvas = document.querySelector('[data-canvas="void"]')
    if (!canvas) return
    if (!voidCtx) voidCtx = canvas.getContext('2d')
    const dpr = window.devicePixelRatio || 1
    const w = Math.max(1, Math.floor(f.w * CHAR_W))
    const h = Math.max(1, Math.floor(f.h * f.char_h))
    if (canvas.width !== w * dpr || canvas.height !== h * dpr) {
      canvas.width = w * dpr
      canvas.height = h * dpr
    }
    voidCtx.setTransform(dpr, 0, 0, dpr, 0, 0)
    voidCtx.fillStyle = f.trail
    voidCtx.fillRect(0, 0, w, h)
    voidCtx.font = f.font
    voidCtx.textBaseline = 'top'
    for (let i = 0; i < f.rows.length; i++) {
      voidCtx.fillStyle = f.normal
      voidCtx.fillText(f.rows[i], 0, i * f.char_h)
    }
    for (const cell of Object.values(f.cells || {})) {
      voidCtx.fillStyle = cell.fill === 'accent' ? f.accent : cell.fill === 'dim' ? f.dim : f.normal
      voidCtx.fillText(cell.c, cell.x, cell.y)
    }
  }

  // ── the generative ambient engine (WebAudio) ───────────────────
  const CHORDS = [
    [110.0, 261.63, 329.63, 659.25],
    [87.31, 220.0, 261.63, 523.25],
    [130.81, 196.0, 329.63, 523.25],
    [98.0, 246.94, 293.66, 587.33],
  ]
  const CHORD_DUR = 4.0

  const engine = { ctx: null, master: null, analyser: null, chordIdx: 0, timer: null }

  function playChord() {
    const ctx = engine.ctx
    if (!ctx) return
    const now = ctx.currentTime
    const chord = CHORDS[engine.chordIdx++ % CHORDS.length]
    chord.forEach((freq, i) => {
      const o1 = ctx.createOscillator()
      o1.type = 'triangle'
      o1.frequency.value = freq
      const o2 = ctx.createOscillator()
      o2.type = 'sine'
      o2.frequency.value = freq * 1.005
      const g = ctx.createGain()
      const peak = 0.05 / (i + 1)
      g.gain.setValueAtTime(0.0001, now)
      g.gain.linearRampToValueAtTime(peak, now + 0.8)
      g.gain.exponentialRampToValueAtTime(0.0001, now + CHORD_DUR + 0.2)
      o1.connect(g)
      o2.connect(g)
      g.connect(engine.analyser)
      o1.start(now)
      o2.start(now)
      o1.stop(now + CHORD_DUR + 0.5)
      o2.stop(now + CHORD_DUR + 0.5)
    })
  }

  const audioHost = {
    start(volume) {
      if (engine.ctx) {
        if (engine.ctx.state === 'suspended') engine.ctx.resume()
        return
      }
      const ctx = new (window.AudioContext || window.webkitAudioContext)()
      engine.ctx = ctx
      const master = ctx.createGain()
      master.gain.value = (volume ?? 0.6) * 0.25
      master.connect(ctx.destination)
      const analyser = ctx.createAnalyser()
      analyser.fftSize = 2048
      analyser.smoothingTimeConstant = 0.8
      analyser.connect(master)
      engine.master = master
      engine.analyser = analyser
      playChord()
      engine.timer = setInterval(playChord, CHORD_DUR * 1000)
    },
    stop() {
      if (engine.timer) clearInterval(engine.timer)
      engine.timer = null
      if (engine.ctx && engine.ctx.state === 'running') engine.ctx.suspend()
    },
    setVolume(v) {
      if (engine.master) engine.master.gain.value = (v ?? 0.6) * 0.25
    },
    switch() {
      const ctx = engine.ctx
      if (!ctx || ctx.state !== 'running') return
      const now = ctx.currentTime
      const o = ctx.createOscillator()
      o.type = 'square'
      o.frequency.value = 180
      const g = ctx.createGain()
      g.gain.setValueAtTime(0.06, now)
      g.gain.exponentialRampToValueAtTime(0.0001, now + 0.09)
      o.connect(g)
      g.connect(ctx.destination)
      o.start(now)
      o.stop(now + 0.1)
    },
    spectrum() {
      if (!engine.ctx || !engine.analyser || engine.ctx.state !== 'running') return null
      const bins = new Uint8Array(engine.analyser.frequencyBinCount)
      engine.analyser.getByteFrequencyData(bins)
      return Array.from(bins.subarray(0, 1024))
    },
  }

  // ── the host operation table ────────────────────────────────────
  const hostImpl = {
    viewport: () => ({ w: window.innerWidth, h: window.innerHeight, dpr: window.devicePixelRatio || 1 }),
    media: () => ({ 'prefers-reduced-motion': window.matchMedia('(prefers-reduced-motion: reduce)').matches }),
    accent: () => getComputedStyle(document.documentElement).getPropertyValue('--c-accent').trim() || '168, 85, 247',
    now: () => performance.now() / 1000,
    log: (msg) => console.log('[deck]', msg),
    class: (arg) => {
      const h = document.documentElement
      if (arg && arg.add) h.classList.add(String(arg.add))
      if (arg && arg.remove) h.classList.remove(String(arg.remove))
    },
    'apply-ops': (arg) => {
      const ops = (arg && arg.ops) || []
      for (const op of ops) applyOp(op)
      return ops.length
    },
    'canvas-texture': (px) => {
      // legacy JSON path (unused by the deck; kept for the fake host shape)
      return null
    },
    'canvas-visualizer': (f) => paintVisualizer(f),
    'audio-start': (v) => audioHost.start(v),
    'audio-stop': () => audioHost.stop(),
    'audio-volume': (v) => audioHost.setVolume(v),
    'audio-switch': () => audioHost.switch(),
    'audio-spectrum': () => audioHost.spectrum(),
    cursor: (nodes) => {
      if (!nodes) return
      for (const [id, n] of Object.entries(nodes)) {
        const el = document.querySelector('[data-node="' + id + '"]')
        if (el) el.style.transform = 'translate3d(' + n.x + 'px, ' + n.y + 'px, 0) scale(' + n.scale + ')'
      }
    },
  }

  // ── the cfunction seam ─────────────────────────────────────────
  function hostCallImpl(state) {
    const name = to_jsstring(L.lua_tolstring(state, 1))
    const argsJson = to_jsstring(L.lua_tolstring(state, 2))
    let payload
    try {
      const args = JSON.parse(argsJson)
      const arg0 = Array.isArray(args) ? args[0] : args
      const fn = hostImpl[name]
      if (!fn) payload = JSON.stringify({ ok: false, error: 'unknown op: ' + name })
      else payload = JSON.stringify({ ok: true, data: fn(arg0) })
    } catch (err) {
      payload = JSON.stringify({ ok: false, error: String(err) })
    }
    const out = to_luastring(payload)
    L.lua_pushlstring(state, out, out.byteLength)
    return 1
  }

  function hostPumpImpl(state) {
    queue.push(['pointer', { x: pointer.x, y: pointer.y, hover: pointer.hover }])
    const out = to_luastring(JSON.stringify({ ok: true, ops: drain() }))
    L.lua_pushlstring(state, out, out.byteLength)
    return 1
  }

  function hostTextureImpl(state) {
    const bytes = L.lua_tolstring(state, 1)
    if (bytes && bytes.byteLength === 256 * 144 * 4) blitTexture(bytes)
    return 0
  }

  // ── boot ───────────────────────────────────────────────────────
  async function boot() {
    const res = await fetch('/js/compiled/main.lua')
    if (!res.ok) throw new Error('main.lua missing — run npm run build')
    const luaSrc = await res.text()

    const state = lauxlib.luaL_newstate()
    lualib.luaL_openlibs(state)
    L.lua_pushcfunction(state, hostCallImpl)
    L.lua_setglobal(state, to_luastring('__host_call'))
    L.lua_pushcfunction(state, hostPumpImpl)
    L.lua_setglobal(state, to_luastring('__host_pump'))
    L.lua_pushcfunction(state, hostTextureImpl)
    L.lua_setglobal(state, to_luastring('__host_texture'))

    if (lauxlib.luaL_loadstring(state, to_luastring(luaSrc)) !== 0) {
      throw new Error('lua load: ' + to_jsstring(L.lua_tolstring(state, -1)))
    }
    if (L.lua_pcall(state, 0, 0, 0) !== 0) {
      throw new Error('lua boot: ' + to_jsstring(L.lua_tolstring(state, -1)))
    }

    const frame = (tMs) => {
      const t = tMs / 1000
      L.lua_getglobal(state, to_luastring('deck_pump'))
      L.lua_pushnumber(state, t)
      if (L.lua_pcall(state, 1, 0, 0) !== 0) {
        const msgLs = L.lua_tolstring(state, -1)
        lauxlib.luaL_traceback(state, state, msgLs, 1)
        console.error('[deck] pump error:', to_jsstring(msgLs), '\n' + to_jsstring(L.lua_tolstring(state, -1)))
        L.lua_settop(state, 0)
      }
      requestAnimationFrame(frame)
    }
    requestAnimationFrame(frame)
    console.log('[deck] booted — one VM, two hosts')
  }

  boot().catch((err) => {
    console.error('[deck] boot failed:', err)
    app.textContent = 'deck offline'
  })
})()
