// uno.config.mjs — the single source of truth for Layer 2 (:aesthetic)
// Tokens, never literals: base/content/brand resolve to CSS variables
// on :root, so the mono ↔ chroma grade switch and the dark ↔ light
// theme switch are pure CSS (R9). The accent is --c-accent; painters
// sample it through untiljapan/palette.
import { defineConfig, presetWind3 } from 'unocss'

export default defineConfig({
  presets: [presetWind3()],
  theme: {
    colors: {
      base: 'rgb(var(--c-base))',
      content: 'rgb(var(--c-content))',
      brand: 'rgb(var(--c-accent))',
    },
    fontFamily: {
      serif: ['Georgia', 'Cambria', '"Times New Roman"', 'serif'],
      sans: [
        '-apple-system',
        'BlinkMacSystemFont',
        '"Segoe UI"',
        'Roboto',
        'Helvetica',
        'Arial',
        'sans-serif',
      ],
      mono: ['ui-monospace', 'SFMono-Regular', 'Menlo', 'Monaco', 'Consolas', 'monospace'],
    },
  },
})
