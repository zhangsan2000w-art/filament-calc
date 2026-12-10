// Node smoke test for the FilamentCalc web demo (Track C).
//
// Strategy: install a minimal DOM mock on globalThis *before* importing the
// compiled MoonBit bundle, so its `init` block binds click handlers against
// the mock. Then simulate the three demo buttons and assert that the output
// panel contains the exact values computed by the MoonBit core library.
//
// Usage:
//   moon build --target js --release --deny-warn
//   node examples/web/smoke.mjs

import assert from "node:assert/strict"
import { existsSync } from "node:fs"
import { dirname, resolve } from "node:path"
import { fileURLToPath, pathToFileURL } from "node:url"

const here = dirname(fileURLToPath(import.meta.url))
const bundlePath = resolve(
  here,
  "../../_build/js/release/build/zhangsan2000w-art/filament-calc/cmd/web/web.js",
)

if (!existsSync(bundlePath)) {
  console.error(
    `missing bundle: ${bundlePath}\nrun first: moon build --target js --release --deny-warn`,
  )
  process.exit(1)
}

// ---------------------------------------------------------------------------
// Minimal DOM mock
// ---------------------------------------------------------------------------
const elements = new Map()

function makeElement(id) {
  const listeners = new Map()
  return {
    id,
    value: "",
    textContent: "",
    innerHTML: "",
    addEventListener(type, fn) {
      if (!listeners.has(type)) listeners.set(type, [])
      listeners.get(type).push(fn)
    },
    click() {
      for (const fn of listeners.get("click") ?? []) fn()
    },
  }
}

function element(id) {
  if (!elements.has(id)) elements.set(id, makeElement(id))
  return elements.get(id)
}

globalThis.document = {
  getElementById: (id) => element(id),
}

// Importing runs the MoonBit `init` block: it renders the material <select>
// options and binds the three buttons.
await import(pathToFileURL(bundlePath).href)

const output = element("output")
const material = element("material")

// The material selector must be populated from the core library presets.
assert.ok(material.innerHTML.includes("PLA-CF"), "material options rendered")
assert.ok(material.innerHTML.includes("ASA"), "material options rendered")

// ---------------------------------------------------------------------------
// 1. One-click Bambu Lab A1 demo
// ---------------------------------------------------------------------------
element("btn-demo").click()
assert.match(output.textContent, /400g/, "demo: net weight")
assert.match(output.textContent, /约 134 米/, "demo: remaining length")
assert.match(output.textContent, /9 个/, "demo: printable count")
assert.equal(element("gross").value, "650", "demo fills gross field")
assert.equal(element("tare").value, "250", "demo fills tare field")
assert.equal(element("model").value, "38", "demo fills model field")

// ---------------------------------------------------------------------------
// 2. Single-spool estimate with a material switch to PLA-CF
// ---------------------------------------------------------------------------
material.value = "PLA-CF"
element("btn-estimate").click()
assert.match(output.textContent, /PLA-CF/, "estimate: material switch")
assert.match(output.textContent, /400g/, "estimate: net weight")
assert.match(output.textContent, /约 129 米/, "estimate: denser filament, shorter length")

// ---------------------------------------------------------------------------
// 3. Multi-part iteration ledger
// ---------------------------------------------------------------------------
element("parts").value = "top:22,bottom:16,wheel:4"
element("btn-parts").click()
assert.match(output.textContent, /多零件打样迭代清单/, "parts: report title")
assert.match(output.textContent, /PLA-CF/, "parts: material kept")
assert.match(output.textContent, /足够打完本组迭代/, "parts: enough filament")
assert.match(output.textContent, /top: 22\.0g/, "parts: ledger line")

// ---------------------------------------------------------------------------
// 4. Error path: malformed input must surface a clean MoonBit-side error
// ---------------------------------------------------------------------------
element("gross").value = "abc"
element("remaining").value = ""
element("btn-estimate").click()
assert.match(output.textContent, /^错误: /, "error prefix rendered")
assert.match(output.textContent, /线轴总重需要一个非负数字/, "error message from MoonBit layer")

console.log("smoke OK: demo, PLA-CF estimate, iteration ledger, and error path all verified")
