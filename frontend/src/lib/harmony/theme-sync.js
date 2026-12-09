// HarmonyOS: the page owns the theme, the native shell has to follow it.
//
// The ArkWeb component paints the whole UI, but the window behind it (visible in the status-bar
// area and on the first frame before Web paints) and the status-bar icons are native. When the
// page resolves dark/light — from a fixed choice or from the system — it tells AppPlugin so the
// native side repaints to match. Without this, flipping the system theme leaves a dark window
// under a light page, which reads as a janky, incomplete switch.
//
// Only loaded in a Harmony build (App.jsx imports it behind VITE_HARMONY). On every other
// platform there is no bridge and the calls are inert.

import { nativeCall, addNativeListener, hasNativeBridge } from './bridge.js'

let lastLight = null

/** Paint the native window and status bar to the page's resolved theme. */
export function syncNativeTheme(light) {
  if (!hasNativeBridge()) return
  light = !!light
  if (lastLight === light) return
  lastLight = light
  nativeCall('App', 'setTheme', { light }).catch(() => { lastLight = null })
}

/** The OS switched light/dark. Only a profile set to 'system' acts on it. */
export function onSystemThemeChange(cb) {
  return addNativeListener('App.systemThemeChange', cb)
}
