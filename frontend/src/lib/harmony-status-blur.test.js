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

  it('keeps the official 0 -> 56vp immersive gradient ramp with a blur that grows with scroll', () => {
    // IMMERSIVE_GRADIENT_BLUR: from completely transparent to blurred over a wider area,
    // blurEffectiveStartOffset 0 / blurEffectiveEndOffset 56 (bpta-spatiality-immersive).
    expect(topBlur).toMatch(/const END = 56/)
    expect(topBlur).toMatch(/IMMERSIVE_GRADIENT_BLUR/)
    expect(topBlur).toMatch(/y \/ END/)
    expect(css).toMatch(/\.top-blur\{[\s\S]*?blur\(calc\(var\(--tb,0\) \* 20px\)\)/)
    expect(css).toMatch(/scrollEffectType\s+IMMERSIVE_GRADIENT_BLUR/)
  })

  it('fades the frost and its tint as one linear ramp, 0% to 100% (1.4.6/r17)', () => {
    const bar = css.match(/\.top-blur\{([\s\S]*?)\}/)
    expect(bar).not.toBeNull()
    const rules = bar[1]
    // the old opaque plateau (#000 44%) and early tint cut-off (transparent 70%) are gone
    expect(rules).not.toMatch(/#000 44%|transparent 70%/)
    // both mask layers and the tint run the full height, steadily, from top to bottom
    expect(rules).toMatch(/-webkit-mask-image:linear-gradient\(to bottom,#000 0%,transparent 100%\)/)
    expect(rules).toMatch(/mask-image:linear-gradient\(to bottom,#000 0%,transparent 100%\)/)
    expect(rules).toMatch(/background:linear-gradient\(to bottom,var\(--bg\) 0%,transparent 100%\)/)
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

  it('draws the falling snow as flakes only, never round dots (1.4.6/r17)', () => {
    const christmas = read('../seasonal/christmas.css')
    const jsx = read('../seasonal/christmas.jsx')
    const flake = christmas.match(/\.xm-flake\{([\s\S]*?)\}/)
    expect(flake).not.toBeNull()
    // no filled circle was left behind as a fallback flake
    expect(flake[1]).not.toMatch(/border-radius|background/)
    expect(christmas).not.toMatch(/\.xm-flake\.xm-star/)
    // every falling span renders the snowflake SVG
    expect(jsx).toMatch(/<span key=\{i\} className="xm-flake"[\s\S]*?<Flake \/>/)
    expect(jsx).not.toMatch(/i % 3 === 0 \? <Flake/)
  })

  it('hangs the workout bulbs off a sagging wire, not a straight CSS border (1.4.6/r18)', () => {
    const css = read('../seasonal/christmas.css')
    const jsx = read('../seasonal/christmas.jsx')
    // the old 1px straight line is gone
    expect(css).not.toMatch(/\.xm-wlights::before/)
    // an inline quadratic wire, matching the other headers' curve
    expect(jsx).toMatch(/const WWIRE = 'M' \+ WSAG\.map\([\s\S]*?Q\$\{[^}]+\} 8 /)
    expect(jsx).toMatch(/<span className=\{'xm-wlights'[\s\S]*?<svg className="xm-wire" viewBox="0 0 300 10"/)
    expect(jsx).toMatch(/WBULBS\.map\(\(\[x, y\], i\) =>[\s\S]*?top: y \+ 'px'/)
  })
})
