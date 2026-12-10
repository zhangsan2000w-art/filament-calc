# FilamentCalc 提交前验收自检报告

- **项目**：`zhangsan2000w-art/filament-calc`（FilamentCalc — 3D 打印耗材计算器）
- **自检日期**：2026-12-10（所有命令均在本机 macOS / Apple Silicon 实际执行）
- **工具链实测**（`moon version --all`）：

  ```text
  moon 0.1.20261207 (454d7df 2026-12-07)
  moonc v1.0.0-rc2+ca74ebe6d (2026-12-04)
  moonrun 0.1.20261207 (454d7df 2026-12-07)
  ```

## 六项验收标准逐项核对

### 1. MoonBit 为主 ✅

| 证据 | 位置 |
|------|------|
| 14 个 `.mbt` 源文件、共 3502 行 MoonBit 代码（不含构建产物） | `src/`、`src/cmd/filament-calc/`、`src/cmd/web/`、`examples/consumer/src/` |
| 现代 `moon.mod` / `moon.pkg` DSL（无 `*.json` 清单） | `moon.mod`、`src/moon.pkg`、`src/cmd/web/moon.pkg` |
| 新语法 `#derive(Eq, @debug.Debug)`、`StringBuilder()`、`@test.assert_eq` | `src/types.mbt`、`src/*_wbtest.mbt` |
| 核心库零外部依赖（仅 `moonbitlang/core`） | `src/moon.pkg`、`src/pkg.generated.mbti` |
| Web 演示同样纯 MoonBit：计算全在 `@lib`，JS 侧仅极薄 `extern "js"` DOM 读写 | `src/cmd/web/main.mbt` |
| Linguist 分类配置，确保 MoonBit 占比统计正确（web 页面/冒烟脚本已标记为 documentation） | `.gitattributes` |

### 2. 工作有效 ✅

- 解决真实问题：拓竹 A1 鼠标外壳多轮打样的耗材余量 / 成本 / 可打个数估算（`README.md` 「项目背景」）。
- 库优先：全部计算逻辑在核心库公开 API（42 个公开函数、3 个类型方法、10 个公开类型，见 `src/pkg.generated.mbti`），CLI、Web 演示入口与 `examples/consumer` 仅为调用方。
- 测试实测（2026-12-10，全部通过、0 警告）：
  - 核心库 `wasm-gc` / `js` / `native`：**22/22 passed**（各后端）
  - CLI `js`：**11/11 passed**
  - Web 演示入口 `js`：**13/13 passed**（表单解析、估算输出、多零件迭代输出与错误提示，无需浏览器）
  - 独立消费者模块：`wasm-gc` **36/36 passed**、`js` **49/49 passed**（工作区连带依赖库与 Web 包测试）
  - Node 冒烟测试 `node examples/web/smoke.mjs`：**通过**（模拟点击「拓竹 A1 演示」「单卷估算(PLA-CF)」「多零件迭代」，断言输出含 `400g`、`约 134 米`、`9 个`、`PLA-CF`、`足够打完本组迭代` 及错误路径）
- 覆盖工程耗材预设（`PLA-CF`/`PETG-HF`/`ASA`）、多零件打样迭代账本（`src/iterations_wbtest.mbt`）、浮点边界（NaN/Infinity/Int64 溢出回退）、重量↔长度往返不变量与 CLI 解析回归（`src/edge_cases_wbtest.mbt`、`src/cmd/filament-calc/edge_cases_wbtest.mbt`）。

### 3. 仓库公开 ✅

- GitHub API 实测：`private: false`，`visibility: public`，`default_branch: main`。
- 地址：<https://github.com/zhangsan2000w-art/filament-calc>
- ⚠️ 提交前待办：本地 `main` 领先 `origin/main`（含本报告与英文 README 的 docs 提交），**最终提交前需执行 `git push`** 并确认 GitHub Actions CI 绿灯。

### 4. 开源合规 ✅

| 证据 | 位置 |
|------|------|
| MIT License 全文 | `LICENSE`（GitHub API 识别 `spdx_id: MIT`） |
| 100% 原创声明、非移植、无第三方代码 | `README.md` / `README.en.md` 「原创性与开源声明」 |
| 行业公开参数（PLA/PETG/ABS/TPU/PLA-CF/PETG-HF/ASA 密度、1.75mm 线径）已标注来源性质 | `README.md` 同节 |
| 模块清单声明 `license = "MIT"` | `moon.mod`、`examples/consumer/moon.mod` |

### 5. 能够运行 ✅

完整验收门禁于 2026-12-10 全部实测通过（exit 0、0 warning）：

```text
moon fmt && moon info                                        → OK
moon check --target wasm-gc|js|native --deny-warn            → OK ×3
moon test -p …filament-calc --target wasm-gc|js|native       → 22/22 ×3
moon test -p …filament-calc/cmd/filament-calc --target js    → 11/11
moon test -p …filament-calc/cmd/web --target js              → 13/13
moon -C examples/consumer test --target wasm-gc              → 36/36
moon -C examples/consumer test --target js                   → 49/49
moon build --target js --release --deny-warn                 → OK（产出 cmd/web/web.js）
node examples/web/smoke.mjs                                  → smoke OK
moon package --list                                          → 干净（仅核心库源码，无 examples/、无 _build/）
moon run src/cmd/filament-calc --target js --release -- --demo → OK
moon run src/cmd/filament-calc --target js --release -- --parts top:22,bottom:16,wheel:4 → OK
```

`--demo` 实测输出（与 README 样例一致）：

```text
材料: PLA (1.24 g/cm³, 1.75mm, 2.98 g/m)
剩余线材: 400g，约 134 米（精确 134.1 米）
单件耗材成本: 约 2.62 元（含余量 41.8g 约 2.88 元）
剩余可打: 9 个（含 10% 余量，打完剩余约 23.8g）
满卷 1kg 参考可打: 23 个（含 10% 余量）
```

CI 自动验收：`.github/workflows/ci.yml` 在每次 push / PR 上重跑上述全部检查、测试与 4 条 CLI 冒烟命令。

### 6. AI 可解释 ✅

| 证据 | 位置 |
|------|------|
| 工程规则与验收门禁成文，AI/人类协作者统一遵循 | `AGENTS.md` |
| 计算公式全部公开（截面积、每米克重、成本、可打个数） | `README.md` / `README.en.md` 「计算方法」 |
| 公开 API 快照可逐函数核对 | `src/pkg.generated.mbti` |
| 10+ 个单一职责、可追踪的规范化提交（`feat/test/fix/docs/chore`） | `git log`（如 `66b0e80 feat(calc)`、`99d684f test(core)`、`5199fed fix(format,cli)`） |
| 中英双语文档，便于评审阅读 | `README.md`、`README.en.md` |

## 结论

六项验收标准全部满足，门禁命令全部实测通过、0 警告。唯一待办：**最终提交前 `git push` 并确认 CI 通过**。
