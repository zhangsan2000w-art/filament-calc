# FilamentCalc — 3D 打印耗材计算器

**中文** | [English](README.en.md)

一个用 [MoonBit](https://www.moonbitlang.com/) 实现的零依赖 3D 打印耗材计算库与命令行工具。

切片软件只告诉你模型要用多少克、多少米，但打样迭代时真正要算的是：
**这卷线还剩多少、够不够再打一版、这一版打样成本多少钱、一卷线能打几个。**
FilamentCalc 把这几笔账一次算清，同时提供可复用的强类型 MoonBit 核心库 API 与跨平台命令行演示。

## 核心功能

- **剩余长度换算**：按线轴称重（含空轴重扣除，支持严格校验与防负截断两种模式）换算剩余线材长度（米）
- **重量 ↔ 长度双向换算**：支持任意密度与线径（默认 `1.75mm`，兼容 `2.85mm` 及自定义规格）
- **单件成本估算**：按模型切片克重与线材单价（元/kg）计算单件净耗材成本及含余量实际成本
- **可打个数与保守估算**：支持按支撑/废料余量比例与单次固定擦料塔损耗向下取整估算，并给出不足一件时的缺口克重
- **批量打样规划**：按计划打样件数反算总耗材克重、总长度、预估总成本及需准备的 1kg 料卷数
- **多零件迭代账本**：按单轮打样包含的多个组件（如上盖 `22g` + 底壳 `16g` + 滚轮架 `4g`）一次核算总耗材、总成本、是否够打与打完剩余量
- **浏览器交互演示**：同一套 MoonBit 核心库编译为 JS 驱动网页计算器（`src/cmd/web` + `examples/web`），表单解析、计算与报告渲染全部在 MoonBit 中完成，页面 JS 仅做 DOM 读写
- **内置常用与工程耗材预设**：内置 PLA / PETG / ABS / TPU 以及 PLA-CF / PETG-HF / ASA 密度、常见空轴重（拓竹复用料盘 250g / 纸盘 180g / 通用塑料盘 220g）及拓竹 A1 默认参数
- **多格式输出**：内置中文报告、英文报告与零依赖 JSON 输出

## 材料预设（1.75mm 线径）

| 材料 | 密度 (g/cm³) | 每米重量 (g/m) | 1kg 长度 (m) |
|------|--------------|----------------|--------------|
| PLA  | 1.24 | 2.98 | 约 335 |
| PETG | 1.27 | 3.05 | 约 327 |
| ABS  | 1.04 | 2.50 | 约 400 |
| TPU  | 1.21 | 2.91 | 约 344 |
| PLA-CF | 1.29 | 3.10 | 约 322 |
| PETG-HF | 1.28 | 3.08 | 约 325 |
| ASA  | 1.07 | 2.57 | 约 389 |

## 工具链与目标后端

本项目已使用 MoonBit 官方最新工具链验证通过：

```text
moon 0.1.20261207 (454d7df 2026-12-07)
moonc v1.0.0-rc2+ca74ebe6d (2026-12-04)
moonrun 0.1.20261207 (454d7df 2026-12-07)
```

- **核心库 (`zhangsan2000w-art/filament-calc`)**：纯计算无外部依赖，支持 `wasm-gc`、`js`、`native` 目标后端（首选 `wasm-gc`）。
- **命令行演示 (`src/cmd/filament-calc`)**：使用 `moonbitlang/core/env` 读取参数，通过 `moon run src/cmd/filament-calc --target js --release -- ...` 运行。
- **浏览器交互演示 (`src/cmd/web`)**：纯 MoonBit 表单解析与状态渲染，仅 `js` 后端（`supported_targets = "+js"`），JS 侧只保留极薄的 `extern "js"` DOM 读写与事件绑定。
- **独立调用方示例 (`examples/consumer`)**：验证外部 MoonBit 模块复用本库公开 API，支持 `wasm-gc` 与 `js`。

工具链安装与更新方式请参考 [MoonBit 官方下载页](https://www.moonbitlang.com/download/)，运行 `moon version --all` 可确认本地版本。

## 快速开始

### 1. 运行命令行演示（拓竹 A1 鼠标外壳打样场景）

场景：拓竹 A1 打鼠标外壳样件，PLA 线轴称重 650g，空轴重 250g，模型切片克重 38g，线材价格 69 元/kg，预留 10% 支撑/废料余量。

```bash
moon run src/cmd/filament-calc --target js --release -- --demo
```

样例输出：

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

### 2. 自定义参数 / JSON / 批量打样规划

```bash
# 指定材料、线轴总重、空轴重、模型克重、单价与余量
moon run src/cmd/filament-calc --target js --release -- \
  --material PETG --gross 750 --tare 250 --model 40 --price 80 --margin 10%

# 直接输入剩余净重并输出 JSON（便于脚本/前端集成）
moon run src/cmd/filament-calc --target js --release -- \
  --remaining 400 --model 38 --price 69 --margin 10 --json

# 批量打样规划（例如需要迭代打印 25 个鼠标外壳）
moon run src/cmd/filament-calc --target js --release -- \
  --material PLA --model 38 --price 69 --batch 25

# 多零件打样迭代账本（如 PLA-CF 鼠标上盖 22g + 底壳 16g + 滚轮架 4g）
moon run src/cmd/filament-calc --target js --release -- \
  --material PLA-CF --gross 650 --tare 250 --price 129 --parts top:22,bottom:16,wheel:4

# 查看内置材料预设表与完整帮助
moon run src/cmd/filament-calc --target js --release -- --list-materials
moon run src/cmd/filament-calc --target js --release -- --help
```

### 3. 作为 MoonBit 核心库调用

在 `moon.mod` 中声明依赖并在 `moon.pkg` 中引入 `"zhangsan2000w-art/filament-calc" @fc`（完整示例见 [examples/consumer](examples/consumer/README.md)）：

```moonbit
let input = @fc.EstimateInput::new(
  @fc.material_pla(),
  650.0,            // 线轴总重 (g)
  38.0,             // 模型切片克重 (g)
  69.0,             // 单价 (元/kg)
  tare_weight_g=250.0,
  margin_ratio=0.10,
)
match @fc.estimate(input) {
  Ok(est) => println(@fc.format_estimate_zh(est))
  Err(err) => println(@fc.format_error_zh(err))
}
```

完整公开接口快照见 [src/pkg.generated.mbti](src/pkg.generated.mbti)。

### 4. 浏览器交互计算器演示（MoonBit → JS）

同一套核心库编译为 JS，驱动 [examples/web/index.html](examples/web/index.html) 网页计算器：支持「单卷余量估算」与「多零件迭代清单」两种模式、7 种材料预设切换与拓竹 A1 一键填入演示。所有计算公式都在 MoonBit 中，页面 JS 仅做 DOM 读写与事件绑定。

```bash
# 构建 JS 产物，然后用本地静态服务器从仓库根目录预览
moon build --target js --release --deny-warn
python3 -m http.server 8080
# 浏览器打开 http://localhost:8080/examples/web/index.html

# 无需浏览器的 Node 冒烟测试（轻量 DOM Mock，模拟点击三个按钮并断言精确输出值）
node examples/web/smoke.mjs
```

详见 [examples/web/README.md](examples/web/README.md)。

## 构建与测试验证

```bash
# 检查所有目标后端（零警告）
moon check --target wasm-gc --deny-warn
moon check --target js --deny-warn
moon check --target native --deny-warn

# 运行核心库与 CLI 测试
moon test -p zhangsan2000w-art/filament-calc --target wasm-gc --release --deny-warn
moon test -p zhangsan2000w-art/filament-calc --target js --release --deny-warn
moon test -p zhangsan2000w-art/filament-calc --target native --release --deny-warn
moon test -p zhangsan2000w-art/filament-calc/cmd/filament-calc --target js --release --deny-warn

# 运行 Web 演示入口测试并构建 JS 产物 + Node 冒烟验证
moon test -p zhangsan2000w-art/filament-calc/cmd/web --target js --release --deny-warn
moon build --target js --release --deny-warn
node examples/web/smoke.mjs

# 运行独立调用方模块测试
moon -C examples/consumer test --target wasm-gc --release --deny-warn
moon -C examples/consumer test --target js --release --deny-warn
```

GitHub Actions 工作流（[.github/workflows/ci.yml](.github/workflows/ci.yml)）在每次 `push` 和 `pull_request` 时自动执行上述检查、测试与 CLI 冒烟验证。

## 计算方法

- 线材截面积 = π × (线径 / 2)²
- 每米克重 = 密度 (g/cm³) × 截面积 (cm²) × 100
- 长度 (m) = 重量 (g) ÷ 每米克重 (g/m)
- 单件成本 = 模型克重 ÷ 1000 × 线材单价（元/kg）
- 单件含余量有效克重 = 模型克重 × (1 + 余量比例) + 单次固定损耗
- 可打个数 = ⌊剩余重量 ÷ 单件含余量有效克重⌋

## 仓库结构

```text
filament-calc/
├── moon.mod                       # MoonBit 模块清单（现代 DSL 格式）
├── moon.work                      # 多模块工作区配置
├── src/
│   ├── moon.pkg                   # 核心库包配置
│   ├── types.mbt                  # 核心数据类型与错误枚举
│   ├── presets.mbt                # 材料/料盘/拓竹 A1 预设
│   ├── calc.mbt                   # 换算、成本、可打个数与批量规划引擎
│   ├── format.mbt                 # 中英文报告、材料表与 JSON 格式化
│   ├── calc_wbtest.mbt            # 核心库单元测试与边界值覆盖
│   ├── edge_cases_wbtest.mbt      # 浮点边界与不变量回归测试
│   ├── iterations_wbtest.mbt      # 工程耗材预设与多零件迭代账本测试
│   ├── pkg.generated.mbti         # 公开 API 接口快照
│   └── cmd/
│       ├── filament-calc/         # CLI 可执行演示及其测试
│       └── web/                   # 浏览器交互演示入口（纯 MoonBit + 极薄 JS DOM 层）
├── examples/
│   ├── consumer/                  # 独立外部消费者示例模块
│   └── web/                       # 极简交互页面 + Node 冒烟测试
└── .github/workflows/ci.yml       # 多后端 CI 自动验收流水线
```

## 项目背景

申报者有一台拓竹 A1，正在参加鼠标设计比赛做多轮外壳打样。每轮迭代都要估算剩余耗材和打样成本，手工换算容易出错，因此做成 MoonBit 核心库与命令行工具自用，并开源给同样做打样迭代的创作者。

## 原创性与开源声明

- 本项目为 **100% 原创 MoonBit 项目**，非移植项目，无第三方代码依赖。
- 材料密度与线径参数为行业公开通用数值（PLA 1.24 g/cm³、PETG 1.27 g/cm³、ABS 1.04 g/cm³、TPU 1.21 g/cm³、PLA-CF 1.29 g/cm³、PETG-HF 1.28 g/cm³、ASA 1.07 g/cm³，线径 1.75mm），计算公式为基础几何与密度换算。
- 许可证：[MIT License](LICENSE)。
