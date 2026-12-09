// HarmonyOS 1.4.6: two fixes driven by the same rule — the page owns its theme, the native
// shell follows it. (1) The permission dialog for the shake sensor is shown once per installed
// version, not on every request. (2) A light/dark system switch reaches a page set to 'system',
// and the native window/status bar repaint to match, so the switch is not left half-dark.
import { describe, expect, it } from 'vitest'
import { readFileSync } from 'node:fs'

const read = rel => readFileSync(new URL(rel, import.meta.url), 'utf8')
const app = read('../App.jsx')
const sync = read('./harmony/theme-sync.js')
const index = read('../../../opengym-harmony/entry/src/main/ets/pages/Index.ets')
const gate = read('../../../opengym-harmony/entry/src/main/ets/common/SensorGate.ets')
const plugin = read('../../../opengym-harmony/entry/src/main/ets/plugins/AppPlugin.ets')
const ability = read('../../../opengym-harmony/entry/src/main/ets/entryability/EntryAbility.ets')
const colors = read('../../../opengym-harmony/entry/src/main/resources/base/element/color.json')

describe('sensor permission asked once per installed version', () => {
  it('persists the decision together with the build version in preferences', () => {
    // The gate must know both what the user chose and for which version, so an update asks once.
    expect(gate).toMatch(/getPreferencesSync\(context, \{ name: STORE \}\)/)
    expect(gate).toMatch(/KEY_VERSION/)
    expect(gate).toMatch(/KEY_DECISION/)
    expect(gate).toMatch(/bundleManager\.getBundleInfoForSelfSync\(/)
    expect(gate).toMatch(/BundleFlag\.GET_BUNDLE_INFO_DEFAULT/)
    expect(gate).toMatch(/\.versionCode/)
    expect(gate).toMatch(/putSync\(KEY_VERSION, this\.version\)/)
    expect(gate).toMatch(/this\.store\.flush\(\)/)
  })

  it('shows the dialog only on first use of a version, then answers silently', () => {
    expect(index).toMatch(/if \(!gate \|\| gate\.shouldAsk\(\)\)/)
    expect(index).toMatch(/showAlertDialog/)
    expect(index).toMatch(/gate\?\.remember\(false\)/)
    expect(index).toMatch(/gate\?\.remember\(true\)/)
    expect(index).toMatch(/if \(gate\.granted\(\)\) \{ event\.request\.grant\(resources\); \} else \{ event\.request\.deny\(\); \}/)
  })
})

describe('light/dark follows the system and the native shell matches', () => {
  it('lets ArkWeb prefers-color-scheme follow the OS without force-darkening the page', () => {
    expect(index).toMatch(/\.darkMode\(WebDarkMode\.Auto\)/)
    expect(index).toMatch(/\.forceDarkAccess\(false\)/)
  })

  it('publishes system colour mode changes through AppStorage and the App plugin', () => {
    expect(ability).toMatch(/import \{[^}]*Configuration[^}]*\} from '@kit\.AbilityKit'/)
    expect(ability).toMatch(/onConfigurationUpdate\(newConfig: Configuration\)/)
    expect(ability).toMatch(/AppStorage\.setOrCreate\('colorMode', newConfig\.colorMode\)/)
    expect(index).toMatch(/@StorageProp\('colorMode'\) @Watch\('onColorModeChange'\)/)
    expect(index).toMatch(/this\.appPlugin\.fireSystemThemeChange\(dark\)/)
    expect(plugin).toMatch(/fireSystemThemeChange\(dark: boolean\)/)
  })

  it('paints the native window and status bar from the page theme, with resource colours', () => {
    expect(plugin).toMatch(/case 'setTheme'/)
    expect(plugin).toMatch(/setWindowBackgroundColor\(ColorMetrics\.resourceColor\(/)
    expect(plugin).toMatch(/light \? \$r\('app\.color\.page_background_light'\) : \$r\('app\.color\.page_background'\)/)
    expect(plugin).toMatch(/isStatusBarLightIcon: !light/)
    // No literal status bar colour is written in code — the system supplies the icons.
    expect(plugin).not.toMatch(/statusBarContentColor/)
    expect(colors).toMatch(/"name": "page_background_light"/)
  })

  it('syncs the shell from the page and subscribes to native theme events on Harmony', () => {
    expect(sync).toMatch(/nativeCall\('App', 'setTheme', \{ light \}\)/)
    expect(sync).toMatch(/onSystemThemeChange/)
    expect(app).toMatch(/if \(HARMONY\)[\s\S]*harmonyThemeP/)
    expect(app).toMatch(/harmonyThemeP\.then\(m => \{ if \(m && lastSyncedLight === light\) m\.syncNativeTheme\(light\) \}\)/)
    expect(app).toMatch(/m\.onSystemThemeChange\(payload => onChange\(payload\?\.dark\)\)/)
  })

  it('resolves a system theme from one shared flag updated by both drivers', () => {
    expect(app).toMatch(/let systemDark = window\.matchMedia\?\.\('\(prefers-color-scheme: dark\)'\)/)
    expect(app).toMatch(/systemDark = !!dark/)
    expect(app).toMatch(/const onChange = \(dark\) =>/)
    expect(app).toMatch(/mql\?\.addEventListener\?\.\('change', onMql\)/)
    // A fixed theme never consults the flag: an explicit dark/light choice is preserved.
    expect(app).toMatch(/theme === 'light' \|\| theme === 'dark'\s*\n\s*\? theme\s*\n\s*: \(systemDark \? 'dark' : 'light'\)/)
  })
})
