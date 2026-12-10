# AGENTS.md — FilamentCalc Engineering & Multi-Agent Rules

This file governs all AI coding agents and human contributors working on `zhangsan2000w-art/filament-calc`.

## 1. Mission & Competition Acceptance Gates
- **Primary language**: Pure MoonBit (`>= 95%` MoonBit by GitHub Linguist). Never add non-MoonBit business logic or heavy host scripts.
- **Library-first reuse value**: Every new calculation feature must live in the reusable core library (`src/`) with clean typed APIs and exported in `src/pkg.generated.mbti` before wiring it into `src/cmd/filament-calc/`.
- **Originality & License**: 100% original code under MIT License. If any third-party reference or formula dataset is added, disclose its source and license explicitly in `README.md`.
- **Continuous traceable commits**: Make small, single-purpose commits (`feat(...)`, `test(...)`, `docs(...)`, `chore(...)`). Never squash real iterative work into a single blob commit.

## 2. MoonBit Toolchain Conventions (`moonc v1.0.0-rc2+`)
- Use modern `moon.mod` and `moon.pkg` DSL files (never `moon.mod.json` or `moon.pkg.json`).
- Use `#derive(Eq, Debug)` before type declarations (do not use legacy trailing `derive(...)` or `derive(Show)`).
- Use `StringBuilder()` (not deprecated `StringBuilder::new()`).
- Use `.trim().to_owned()` on `StringView` (not deprecated `.to_string()`).
- Use prelude `assert_true(...)` / `assert_false(...)` and `@test.assert_eq(...)` / `@test.fail(...)` in tests.
- Keep zero external package dependencies in `src/` (only `moonbitlang/core`).

## 3. Mandatory Verification Gate (Run Before Every Commit)
```bash
moon version --all
moon fmt
moon info
moon check --target wasm-gc --deny-warn
moon check --target js --deny-warn
moon check --target native --deny-warn
moon test -p zhangsan2000w-art/filament-calc --target wasm-gc --release --deny-warn
moon test -p zhangsan2000w-art/filament-calc --target js --release --deny-warn
moon test -p zhangsan2000w-art/filament-calc --target native --release --deny-warn
moon test -p zhangsan2000w-art/filament-calc/cmd/filament-calc --target js --release --deny-warn
moon -C examples/consumer test --target wasm-gc --release --deny-warn
moon -C examples/consumer test --target js --release --deny-warn
moon run src/cmd/filament-calc --target js --release -- --demo
```
No commit is complete unless every command above exits 0 with **0 warnings**.
