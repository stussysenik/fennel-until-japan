#!/usr/bin/env node
// ── audit.mjs — the factory gate ─────────────────────────────────
// One command, zero dependencies beyond node + fennel. Reads the
// charter manifest, runs the quantitative checks, runs the unit
// suite on Fengari (the same VM as the browser), updates
// spec/wip.json, prints the committee table.
// A requirement without a number is a wish. A number without a
// requirement is noise.
import { readFileSync, writeFileSync, readdirSync, statSync, existsSync } from 'node:fs'
import { join, relative } from 'node:path'
import { spawnSync } from 'node:child_process'

const ROOT = process.cwd()
const manifest = JSON.parse(readFileSync(join(ROOT, 'spec/manifest.json'), 'utf8'))
const wipPath = join(ROOT, 'spec/wip.json')
const wip = existsSync(wipPath) ? JSON.parse(readFileSync(wipPath, 'utf8')) : { runs: [] }

const verdicts = []
const report = (id, pass, metric) => {
  verdicts.push({ id, pass, metric })
  console.log(`  ${pass ? 'PASS' : 'FAIL'}  ${id}  —  ${metric}`)
}

const walk = (dir, acc = []) => {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name)
    const st = statSync(p)
    if (st.isDirectory()) walk(p, acc)
    else if (/\.(fnl|lua|js|mjs|css|html|edn|json|md)$/.test(name)) acc.push(p)
  }
  return acc
}

const countLines = (p) => readFileSync(p, 'utf8').split('\n').length

// ── R7 — budget accounting ───────────────────────────────────────
const files = walk(join(ROOT, 'src'))
const totals = {}
let grand = 0
for (const f of files) {
  const dir = relative(ROOT, f).split('/')[0]
  const n = countLines(f)
  totals[dir] = (totals[dir] || 0) + n
  grand += n
}
const dirCaps = manifest.budgets['per-dir']
const prev = wip.runs.length ? wip.runs[wip.runs.length - 1] : null
const delta = prev ? grand - prev.total : grand
const over = Object.entries({ ...dirCaps, total: manifest.budgets.total }).filter(
  ([k, cap]) => (k === 'total' ? grand : totals[k] || 0) > cap
)

console.log('R7 — budget accounting')
for (const [k, n] of Object.entries(totals))
  console.log(`      ${k.padEnd(12)} ${String(n).padStart(7)} lines (cap ${dirCaps[k]})`)
console.log(
  `      ${'total'.padEnd(12)} ${String(grand).padStart(7)} lines (cap ${manifest.budgets.total})  Δ${delta >= 0 ? '+' : ''}${delta}`
)
report(
  'R7',
  over.length === 0,
  over.length
    ? `cap breach: ${over.map(([k]) => k).join(', ')}`
    : `${grand} ≤ ${manifest.budgets.total}`
)

if (over.length > 0) {
  console.log('\nVERDICT: FAIL — budget breached; tests skipped (factory halt).')
  process.exit(1)
}

// ── R3 — numeral lean ────────────────────────────────────────────
// Raw digits in RENDERED COPY are forbidden. Data and machinery are
// exempt: a token (no spaces, ASCII, class/version/hex shaped) is
// data, not copy. Numbers as literals are never scanned.
const lean = manifest.numeralLean
let violations = []
for (const dir of lean.scope) {
  for (const f of walk(join(ROOT, dir))) {
    if (!f.endsWith('.fnl')) continue
    if (f.includes('/specs/')) continue
    const src = readFileSync(f, 'utf8')
    let inBlock = false
    for (const line of src.split('\n')) {
      if (inBlock && line.includes('"])')) inBlock = false
      if (/;;\s*@quoted-source/.test(line)) inBlock = true
      if (inBlock) continue
      for (const m of line.matchAll(/"(.*?)"/g)) {
        const s = m[1]
        if (!/\d/.test(s)) continue
        if (s.includes('%')) continue
        const isToken = /^(?:[\w:/_.%·-]|\[|\])+$/.test(s)
        const isClassList = s
          .trim()
          .split(/\s+/)
          .every((w) => /^(?:[-a-z#!]|\[)+(?:[a-z0-9:#/._%(),!*&@{}]|\[|\]|-)*$/.test(w))
        const exempt =
          isToken ||
          isClassList ||
          lean.exemptStrings.includes(s) ||
          lean.exemptPatterns.some((re) => new RegExp(re).test(s))
        if (!exempt) violations.push(`${relative(ROOT, f)}: ${s}`)
      }
    }
  }
}
console.log('\nR3 — numeral lean (raw digits in rendered copy are forbidden)')
report(
  'R3',
  violations.length === 0,
  violations.length ? violations.slice(0, 5).join(' | ') : '0 violations'
)

// ── R4 — rail invariants (static) ────────────────────────────────
console.log('\nR4 — review rail outside the experience')
const rail = manifest.rail
const railPath = join(ROOT, rail.file)
if (!existsSync(railPath)) {
  report('R4', false, `MISSING rail file: ${rail.file}`)
} else {
  const railSrc = readFileSync(railPath, 'utf8')
  const closed = railSrc.includes(rail.closedBranch)
  const open = railSrc.includes(rail.openBranch)
  report(
    'R4',
    closed && open,
    `closed=${closed ? rail.closedBranch : 'MISSING'}; open=${open ? rail.openBranch : 'MISSING'}`
  )
}

// ── R1 — frame locked (static: no scroll machinery in source) ────
console.log('\nR1 — frame locked, read never scrolled')
const scrollMachinery =
  /(scroll(?:Height|Top|To|IntoView)|overflow[-\w]*scroll|snap-(?:x|y)|scroll-smooth)/
let scrollHits = []
for (const f of walk(join(ROOT, 'src'))) {
  const src = readFileSync(f, 'utf8')
  if (scrollMachinery.test(src)) scrollHits.push(relative(ROOT, f))
}
report(
  'R1',
  scrollHits.length === 0,
  scrollHits.length ? scrollHits.join(', ') : 'no scroll machinery in src'
)

// ── R9 — the grade is one source of truth ───────────────────────
console.log('\nR9 — grade fidelity (no hardcoded accent literals)')
const accentHits = []
for (const f of walk(join(ROOT, 'src'))) {
  const src = readFileSync(f, 'utf8')
  if (/(251,\s*135,\s*94|fb875e|230,\s*80,\s*40|187,\s*153,\s*255)/i.test(src)) {
    accentHits.push(relative(ROOT, f))
  }
}
report(
  'R9',
  accentHits.length === 0,
  accentHits.length ? accentHits.join(', ') : 'accent sampled only from --c-accent'
)

// ── R10 — show, don't tell ───────────────────────────────────────
// Text is the most human-facing element of the deck. Copy may BE the
// work (titles, names, places, data readouts) but must never EXPLAIN
// the machine: no fake listings, no dictionary definitions, no
// phonetics, no self-describing status labels. The visual does the
// telling; the word is the artifact, not the annotation.
console.log("\nR10 — show, don't tell (no fake listings, no definitions, no status labels)")
const tell = manifest.showDontTell
const tells = []
const phonetic = /\/ [\wˈæɛɜɪɔʊʌəːɨʃʧŋθð·'-]{1,30} \//
const labelColon = /^[A-Z][A-Z0-9 ]{1,28}: /
const banned = new RegExp(`\\b(${tell.bannedWords.join('|')})\\b`, 'i')
for (const f of walk(join(ROOT, 'src'))) {
  if (!f.endsWith('.fnl')) continue
  if (f.includes('/specs/')) continue
  const src = readFileSync(f, 'utf8')
  for (const m of src.matchAll(/"(.*?)"/g)) {
    const s = m[1]
    if (tell.exemptStrings.includes(s)) continue
    if (s.includes('@quoted-source')) {
      tells.push(`${relative(ROOT, f)}: quoted-listing marker (fake listings are banned)`)
    } else if (phonetic.test(s)) {
      tells.push(`${relative(ROOT, f)}: ${s}`)
    } else if (labelColon.test(s)) {
      tells.push(`${relative(ROOT, f)}: ${s}`)
    } else if (banned.test(s)) {
      tells.push(`${relative(ROOT, f)}: ${s}`)
    }
  }
}
report(
  'R10',
  tells.length === 0,
  tells.length ? tells.slice(0, 5).join(' | ') : '0 violations — the deck shows, never tells'
)

// ── R2 — layout solver sweep (dynamic, via the suite) ────────────
console.log('\nR2 — deterministic pixels (chrome rects solved, no overlap)')
const sweep = spawnSync('node', [join(ROOT, 'scripts/sweep.mjs')], { cwd: ROOT, encoding: 'utf8' })
const sweepOk = sweep.status === 0
report(
  'R2',
  sweepOk,
  sweepOk ? (sweep.stdout || 'no-overlap sweep passed').trim() : sweep.stderr || 'sweep failed'
)

// ── R5/R6 — unit tests ───────────────────────────────────────────
console.log('\nR5/R6 — unit tests (mini-test suite on Fengari)')
const run = spawnSync('node', [join(ROOT, 'scripts/test.mjs')], { cwd: ROOT, encoding: 'utf8' })
const out = run.stdout + run.stderr
const m = out.match(/(\d+) assertions?[.,\s]*?(\d+) failures?, (\d+) errors?\./)
const failures = m ? Number(m[2]) + Number(m[3]) : NaN
const ok = run.status === 0 && failures === 0
report('R5', ok, m ? m[0].trim() : 'no summary found')
report('R6', ok, m ? m[0].trim() : 'no summary found')
if (!ok)
  console.log(
    out
      .split('\n')
      .filter((l) => l.includes('FAIL'))
      .join('\n')
  )

// ── persist factory state ────────────────────────────────────────
wip.runs.push({
  at: new Date().toISOString(),
  total: grand,
  delta,
  verdicts,
  resume: verdicts.some((v) => !v.pass)
    ? `Fix failing requirements: ${verdicts
        .filter((v) => !v.pass)
        .map((v) => v.id)
        .join(', ')}`
    : 'None — deck meets charter; next: runtime committee sweep.',
})
writeFileSync(wipPath, JSON.stringify(wip, null, 2))

const failed = verdicts.filter((v) => !v.pass)
console.log(`\nRESUME: ${wip.runs[wip.runs.length - 1].resume}`)
console.log(
  `VERDICT: ${failed.length === 0 ? 'PASS — deck meets charter' : `FAIL — ${failed.map((v) => v.id).join(', ')}`}`
)
process.exit(failed.length === 0 ? 0 : 1)
