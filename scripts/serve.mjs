#!/usr/bin/env node
// ── serve.mjs — dev server ──────────────────────────────────────
// Serves public/ on :8080, rebuilds the Lua bundle on .fnl changes,
// and spawns the UnoCSS watcher. Zero dependencies (node:http).
import { createServer } from 'node:http'
import { readFileSync, statSync, existsSync, watch } from 'node:fs'
import { join, extname } from 'node:path'
import { spawn, spawnSync } from 'node:child_process'

const ROOT = process.cwd()
const PORT = process.env.PORT || 8080
const MIME = {
  '.html': 'text/html',
  '.js': 'text/javascript',
  '.css': 'text/css',
  '.lua': 'text/plain',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.json': 'application/json',
  '.map': 'application/json',
}

function rebuild() {
  const res = spawnSync('node', ['scripts/build.mjs'], { cwd: ROOT, encoding: 'utf8' })
  console.log(res.stdout || res.stderr)
}

rebuild()

const cssWatch = spawn(
  'npx',
  ['unocss', '--watch', 'src/**/*.{fnl,lua}', 'public/*.{html,css}', '-o', 'public/uno.css'],
  {
    cwd: ROOT,
    stdio: 'inherit',
  }
)

const server = createServer((req, res) => {
  const urlPath = decodeURIComponent(req.url.split('?')[0])
  const filePath = urlPath === '/' ? '/index.html' : urlPath
  const full = join(ROOT, 'public', filePath)
  if (!existsSync(full) || !statSync(full).isFile()) {
    res.writeHead(404).end('not found')
    return
  }
  const body = readFileSync(full)
  res.writeHead(200, { 'content-type': MIME[extname(full)] || 'application/octet-stream' })
  res.end(body)
})

server.listen(PORT, () => console.log(`[serve.mjs] http://localhost:${PORT}`))

let pending = false
watch(join(ROOT, 'src'), { recursive: true }, () => {
  if (pending) return
  pending = true
  setTimeout(() => {
    pending = false
    rebuild()
  }, 80)
})

process.on('SIGINT', () => {
  cssWatch.kill()
  server.close()
  process.exit(0)
})
