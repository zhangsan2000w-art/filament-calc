# FilamentCalc Web 演示（MoonBit → JS）

纯 MoonBit 驱动的浏览器交互计算器：表单解析、计算与报告渲染全部在 MoonBit
核心库（`src/cmd/web/main.mbt` 调用 `@lib`）中完成，编译为 JS 后由
`index.html` 加载；JS 侧仅保留极薄的 `extern "js"` DOM 读写与事件绑定，
页面里不含任何计算公式。

## 一行命令构建

```bash
moon build --target js --release --deny-warn
```

产物路径：

```text
_build/js/release/build/zhangsan2000w-art/filament-calc/cmd/web/web.js
```

## 本地静态服务器预览

构建后可直接在浏览器打开 `examples/web/index.html`。如果通过 HTTP 预览，
请从**仓库根目录**启动静态服务器，确保页面能通过相对路径找到构建产物。

```bash
# 在仓库根目录执行（任选其一）
python3 -m http.server 8080
npx serve -l 8080 .
```

然后浏览器打开：<http://localhost:8080/examples/web/index.html>

页面提供三个操作：

- **单卷估算**：按当前表单计算剩余线材、单件成本与可打个数
- **多零件迭代**：按「多零件清单」（如 `top:22,bottom:16,wheel:4`）核算本轮迭代总耗材、总成本与是否够打
- **拓竹 A1 演示**：一键填入拓竹 A1 鼠标外壳打样示例参数并计算

材料下拉框的 7 个预设（PLA / PETG / ABS / TPU / PLA-CF / PETG-HF / ASA）
由 MoonBit 侧从核心库 `all_materials()` 渲染，非 HTML 硬编码。

## Node 冒烟测试（无需浏览器）

`smoke.mjs` 在 Node.js 中用轻量 DOM Mock 直接 `import` 编译产物，模拟点击
三个按钮并断言输出文本包含核心库计算的精确值：

```bash
moon build --target js --release --deny-warn
node examples/web/smoke.mjs
# 期望输出: smoke OK: demo, PLA-CF estimate, iteration ledger, and error path all verified
```

## MoonBit 层单元测试

表单解析、估算输出、多零件迭代输出与错误提示的纯 MoonBit 测试（同样无需浏览器）：

```bash
moon test -p zhangsan2000w-art/filament-calc/cmd/web --target js --release --deny-warn
```
