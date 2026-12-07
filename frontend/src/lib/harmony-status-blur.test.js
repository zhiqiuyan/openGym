// HarmonyOS draws the HDS title-bar gradient blur in the page (components/TopBlur.jsx) because
// the scrolling happens inside one ArkWeb component. Upstream 1.4.6 added a fixed status-bar
// frost that sits above it: without an explicit platform switch the scroll ramp is covered by a
// hard band. Check the three halves of the contract — the marker, the CSS override and the ramp.
import { describe, expect, it } from 'vitest'
import { readFileSync } from 'node:fs'

const read = rel => readFileSync(new URL(rel, import.meta.url), 'utf8')
const css = read('../index.css')
const app = read('../App.jsx')
const topBlur = read('../components/TopBlur.jsx')

describe('the status bar blur on HarmonyOS', () => {
  it('marks the Harmony build so the stylesheet can switch the fixed frost off', () => {
    expect(app).toMatch(/HARMONY && authed && <TopBlur/)
    expect(app).toMatch(/if \(HARMONY\) document\.documentElement\.dataset\.harmony = '1'/)
  })

  it('lets the gradient own the top of the screen, without the upstream band', () => {
    expect(css).toMatch(/body::before\{content:''/)
    expect(css).toMatch(/:root\[data-harmony\] body::before\{display:none\}/)
  })

  it('keeps the official 0 -> 64vp ramp with a blur that grows with scroll', () => {
    expect(topBlur).toMatch(/const END = 64/)
    expect(topBlur).toMatch(/y \/ END/)
    expect(css).toMatch(/\.top-blur\{[\s\S]*?blur\(calc\(var\(--tb,0\) \* 20px\)\)/)
  })

  it('paints no colour band behind the header fairy lights (1.4.6/r16)', () => {
    const christmas = read('../seasonal/christmas.css')
    const vignette = christmas.match(/:root\[data-season="christmas"\]\[data-xm-tint\] body::after\{([\s\S]*?)\}/)
    expect(vignette).not.toBeNull()
    // the old top pair - berry red / warm gold - sat exactly behind the strip
    expect(vignette[1]).not.toMatch(/at 0% 0%|at 100% 0%|warm gold/i)
    expect(vignette[1]).toMatch(/at 0% 100%/)
    expect(vignette[1]).toMatch(/at 100% 100%/)
    // the strip itself paints nothing behind the bulbs
    const strip = christmas.match(/\.xm-lights\{([\s\S]*?)\}/)
    expect(strip).not.toBeNull()
    expect(strip[1]).not.toMatch(/background/)
  })
})
