# FilamentCalc — 3D Printing Filament Calculator

[中文](README.md) | **English**

A zero-dependency 3D printing filament calculation library and CLI tool written in [MoonBit](https://www.moonbitlang.com/).

Slicer software only tells you how many grams and meters a model needs. But during prototyping iterations the real questions are:
**how much filament is left on this spool, is it enough for one more revision, how much does this iteration cost, and how many parts can one spool print?**
FilamentCalc answers all of them at once, and ships a reusable, strongly typed MoonBit core library API plus a cross-platform CLI demo.

## Core Features

- **Remaining length from spool weight**: converts a weighed spool (with tare weight deduction; both strict-validation and negative-clamping modes) into remaining filament length in meters
- **Weight ↔ length round-trip conversion**: any density and filament diameter (default `1.75mm`, also supports `2.85mm` and custom specs)
- **Per-part cost estimation**: net filament cost per sliced part from model weight and filament price (CNY/kg), with and without waste margin
- **Printable count with conservative estimates**: floor-based count using support/waste margin ratio and per-print fixed purge-tower waste, plus the shortage in grams when less than one part remains
- **Batch prototyping planner**: from a planned part count, derives total filament weight, total length, estimated total cost, and how many 1kg spools to prepare
- **Multi-part iteration ledger**: evaluates an entire multi-component print session (e.g., mouse top shell 22g + bottom shell 16g + wheel bracket 4g) for total filament, cost, spool sufficiency, and leftover mass/length
- **Browser interactive demo**: the same MoonBit core library compiled to JS drives a web calculator (`src/cmd/web` + `examples/web`); all form parsing, calculation, and report rendering happen in MoonBit, with an ultra-thin JS DOM read/write layer
- **Built-in standard & engineering presets**: PLA / PETG / ABS / TPU plus PLA-CF / PETG-HF / ASA densities, common spool tare weights (Bambu reusable spool 250g / cardboard spool 180g / generic plastic spool 220g), and Bambu Lab A1 defaults
- **Multiple output formats**: built-in Chinese report, English report, and zero-dependency JSON output

## Material Presets (1.75mm diameter)

| Material | Density (g/cm³) | Weight per meter (g/m) | Length per 1kg (m) |
|----------|-----------------|------------------------|--------------------|
| PLA  | 1.24 | 2.98 | ~335 |
| PETG | 1.27 | 3.05 | ~327 |
| ABS  | 1.04 | 2.50 | ~400 |
| TPU  | 1.21 | 2.91 | ~344 |
| PLA-CF | 1.29 | 3.10 | ~322 |
| PETG-HF | 1.28 | 3.08 | ~325 |
| ASA  | 1.07 | 2.57 | ~389 |

## Toolchain & Target Backends

This project is verified with the latest official MoonBit toolchain:

```text
moon 0.1.20261207 (454d7df 2026-12-07)
moonc v1.0.0-rc2+ca74ebe6d (2026-12-04)
moonrun 0.1.20261207 (454d7df 2026-12-07)
```

- **Core library (`zhangsan2000w-art/filament-calc`)**: pure calculation with no external dependencies; supports `wasm-gc`, `js`, and `native` backends (`wasm-gc` preferred).
- **CLI demo (`src/cmd/filament-calc`)**: reads arguments via `moonbitlang/core/env`; run with `moon run src/cmd/filament-calc --target js --release -- ...`.
- **Browser interactive demo (`src/cmd/web`)**: pure-MoonBit form parsing and state rendering over an ultra-thin `extern "js"` DOM layer; `js` backend only (`supported_targets = "+js"`).
- **Independent consumer example (`examples/consumer`)**: proves an external MoonBit module can reuse the library's public API; supports `wasm-gc` and `js`.

For toolchain installation and updates see the [official MoonBit download page](https://www.moonbitlang.com/download/); run `moon version --all` to confirm your local versions.

## Quick Start

### 1. Run the CLI demo (Bambu Lab A1 mouse-shell prototyping scenario)

Scenario: printing mouse-shell prototypes on a Bambu Lab A1. The PLA spool weighs 650g gross with a 250g tare, the sliced model weighs 38g, filament costs 69 CNY/kg, and 10% support/waste margin is reserved.

```bash
moon run src/cmd/filament-calc --target js --release -- --demo
```

Sample output (Chinese default; add `--lang en` for English):

```text
=== FilamentCalc 演示（拓竹 A1 鼠标外壳打样）===
输入: PLA | 线轴总重 650g（空轴 250g）| 模型 38g | 单价 69 元/kg | 余量 10%
------------------------------------------------------------
材料: PLA (1.24 g/cm³, 1.75mm, 2.98 g/m)
剩余线材: 400g，约 134 米（精确 134.1 米）
单件耗材成本: 约 2.62 元（含余量 41.8g 约 2.88 元）
剩余可打: 9 个（含 10% 余量，打完剩余约 23.8g）
满卷 1kg 参考可打: 23 个（含 10% 余量）
```

### 2. Custom parameters / JSON / batch planning

```bash
# Specify material, gross spool weight, tare weight, model weight, price, and margin
moon run src/cmd/filament-calc --target js --release -- \
  --material PETG --gross 750 --tare 250 --model 40 --price 80 --margin 10%

# Provide remaining net weight directly and output JSON (easy to integrate with scripts/frontends)
moon run src/cmd/filament-calc --target js --release -- \
  --remaining 400 --model 38 --price 69 --margin 10 --json

# Batch prototyping plan (e.g. 25 mouse-shell iterations)
moon run src/cmd/filament-calc --target js --release -- \
  --material PLA --model 38 --price 69 --batch 25

# Multi-part iteration ledger (e.g. PLA-CF top shell 22g + bottom shell 16g + wheel bracket 4g)
moon run src/cmd/filament-calc --target js --release -- \
  --material PLA-CF --gross 650 --tare 250 --price 129 --parts top:22,bottom:16,wheel:4 --lang en

# Show the built-in material preset table and full help
moon run src/cmd/filament-calc --target js --release -- --list-materials
moon run src/cmd/filament-calc --target js --release -- --help
```

### 3. Use as a MoonBit core library

Declare the dependency in your `moon.mod` and import `"zhangsan2000w-art/filament-calc" @fc` in your `moon.pkg` (full example in [examples/consumer](examples/consumer/README.md)):

```moonbit
let input = @fc.EstimateInput::new(
  @fc.material_pla(),
  650.0,            // gross spool weight (g)
  38.0,             // sliced model weight (g)
  69.0,             // price (CNY/kg)
  tare_weight_g=250.0,
  margin_ratio=0.10,
)
match @fc.estimate(input) {
  Ok(est) => println(@fc.format_estimate_en(est))
  Err(err) => println(@fc.format_error_en(err))
}
```

The full public API snapshot is in [src/pkg.generated.mbti](src/pkg.generated.mbti).

### 4. Browser interactive calculator demo (MoonBit → JS)

The same core library compiles to JS and drives the [examples/web/index.html](examples/web/index.html) calculator: single-spool estimate mode, multi-part iteration ledger mode (`--parts` style input), 7 switchable material presets, and one-click Bambu Lab A1 demo fill. Every formula lives in MoonBit; the page's JS only reads/writes the DOM and binds events.

```bash
# Build the JS bundle, then preview from the repository root with a static server
moon build --target js --release --deny-warn
python3 -m http.server 8080
# Open http://localhost:8080/examples/web/index.html in a browser

# Browser-free Node smoke test (lightweight DOM mock; simulates the three
# button clicks and asserts exact computed values in the output panel)
node examples/web/smoke.mjs
```

See [examples/web/README.md](examples/web/README.md) for details.

## Build & Test Verification

```bash
# Check all target backends (zero warnings)
moon check --target wasm-gc --deny-warn
moon check --target js --deny-warn
moon check --target native --deny-warn

# Run core library and CLI tests
moon test -p zhangsan2000w-art/filament-calc --target wasm-gc --release --deny-warn
moon test -p zhangsan2000w-art/filament-calc --target js --release --deny-warn
moon test -p zhangsan2000w-art/filament-calc --target native --release --deny-warn
moon test -p zhangsan2000w-art/filament-calc/cmd/filament-calc --target js --release --deny-warn

# Run the web demo entry tests, build the JS bundle, and smoke-test it in Node
moon test -p zhangsan2000w-art/filament-calc/cmd/web --target js --release --deny-warn
moon build --target js --release --deny-warn
node examples/web/smoke.mjs

# Run the independent consumer module tests
moon -C examples/consumer test --target wasm-gc --release --deny-warn
moon -C examples/consumer test --target js --release --deny-warn
```

The GitHub Actions workflow ([.github/workflows/ci.yml](.github/workflows/ci.yml)) automatically runs all checks, tests, and CLI smoke tests on every `push` and `pull_request`.

## Calculation Method

- Filament cross-section area = π × (diameter / 2)²
- Grams per meter = density (g/cm³) × cross-section area (cm²) × 100
- Length (m) = weight (g) ÷ grams per meter (g/m)
- Unit cost = model weight ÷ 1000 × filament price (CNY/kg)
- Effective per-part weight with margin = model weight × (1 + margin ratio) + fixed per-print waste
- Printable count = ⌊remaining weight ÷ effective per-part weight⌋

## Repository Layout

```text
filament-calc/
├── moon.mod                       # MoonBit module manifest (modern DSL format)
├── moon.work                      # Multi-module workspace config
├── src/
│   ├── moon.pkg                   # Core library package config
│   ├── types.mbt                  # Core data types and error enum
│   ├── presets.mbt                # Material / spool / Bambu A1 presets
│   ├── calc.mbt                   # Conversion, cost, printable-count, and batch-planning engine
│   ├── format.mbt                 # Chinese/English reports, material table, and JSON formatting
│   ├── calc_wbtest.mbt            # Core library unit tests and boundary coverage
│   ├── edge_cases_wbtest.mbt      # Floating-point edge-case and invariant regression tests
│   ├── iterations_wbtest.mbt      # Engineering filament presets and multi-part iteration ledger tests
│   ├── pkg.generated.mbti         # Public API snapshot
│   └── cmd/
│       ├── filament-calc/         # CLI executable demo and its tests
│       └── web/                   # Browser demo entry (pure MoonBit + ultra-thin JS DOM layer)
├── examples/
│   ├── consumer/                  # Independent external consumer example module
│   └── web/                       # Minimal interactive page + Node smoke test
└── .github/workflows/ci.yml       # Multi-backend CI acceptance pipeline
```

## Project Background

The author owns a Bambu Lab A1 and is iterating on mouse-shell prototypes for a mouse design competition. Every iteration requires estimating remaining filament and prototyping cost, and doing the conversions by hand is error-prone — so this became a MoonBit core library and CLI tool for personal use, open-sourced for fellow prototyping creators.

## Originality & Open-Source Statement

- This is a **100% original MoonBit project** — not a port, with no third-party code dependencies.
- Material density and diameter values are commonly published industry figures (PLA 1.24 g/cm³, PETG 1.27 g/cm³, ABS 1.04 g/cm³, TPU 1.21 g/cm³, PLA-CF 1.29 g/cm³, PETG-HF 1.28 g/cm³, ASA 1.07 g/cm³, 1.75mm diameter); the formulas are basic geometry and density conversion.
- License: [MIT License](LICENSE).
