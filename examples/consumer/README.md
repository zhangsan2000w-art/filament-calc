# FilamentCalc Consumer Example

这是一个独立的 MoonBit 模块示例，用于验证外部项目直接依赖 `zhangsan2000w-art/filament-calc` 核心库公开 API 的可复用性。

## 运行测试

```bash
moon -C examples/consumer test --target wasm-gc --release --deny-warn
moon -C examples/consumer test --target js --release --deny-warn
```
