///|
fn pow10_i64(decimals : Int32) -> Int64 {
  let mut scale : Int64 = 1L
  let mut i = 0
  while i < decimals {
    scale = scale * 10L
    i = i + 1
  }
  scale
}

///|
/// Largest magnitude whose fixed-point scaling (`value * 10^decimals`, up to
/// `10^6`) is still guaranteed to fit in `Int64` without saturating. Beyond it
/// `format_fixed` falls back to the plain decimal string.
const MAX_FIXED_MAGNITUDE : Double = 9.0e18

///|
/// Format a finite `Double` with a fixed number of decimal places (half-away-from-zero).
/// Non-finite inputs and magnitudes whose scaled value would overflow `Int64`
/// fall back to the plain decimal string.
pub fn format_fixed(value : Double, decimals : Int32) -> String {
  let d = if decimals < 0 { 0 } else if decimals > 6 { 6 } else { decimals }
  if !is_finite(value) {
    return value.to_string()
  }
  let neg = value < 0.0
  let abs_val = if neg { -value } else { value }
  let scale_i64 = pow10_i64(d)
  let scaled_double = abs_val * scale_i64.to_double()
  if scaled_double >= MAX_FIXED_MAGNITUDE {
    return value.to_string()
  }
  let scaled = (scaled_double + 0.5).to_int64()
  let int_part = scaled / scale_i64
  let frac_part = scaled % scale_i64
  let sign = if neg && scaled != 0L { "-" } else { "" }
  if d == 0 {
    return "\{sign}\{int_part}"
  }
  let frac_raw = frac_part.to_string()
  let buf = StringBuilder()
  buf.write_string(sign)
  buf.write_string(int_part.to_string())
  buf.write_char('.')
  let mut pad = d - frac_raw.length()
  while pad > 0 {
    buf.write_char('0')
    pad = pad - 1
  }
  buf.write_string(frac_raw)
  buf.to_string()
}

///|
fn format_compact_weight(value : Double) -> String {
  if !is_finite(value) || value.abs() >= MAX_FIXED_MAGNITUDE {
    return value.to_string()
  }
  let rounded = (value + 0.5).to_int64().to_double()
  if (value - rounded).abs() < 1.0e-6 {
    format_fixed(value, 0)
  } else {
    format_fixed(value, 1)
  }
}

///|
fn format_margin_pct(margin_ratio : Double) -> String {
  format_compact_weight(margin_ratio * 100.0)
}

///|
/// Format a `PrintEstimate` as a concise Chinese report matching the README output style.
pub fn format_estimate_zh(
  est : PrintEstimate,
  currency~ : String = "元",
) -> String {
  let buf = StringBuilder()
  let net_str = format_compact_weight(est.net_weight_g)
  let len_approx = format_fixed(est.remaining_length_m, 0)
  let len_exact = format_fixed(est.remaining_length_m, 1)
  let unit_cost_str = format_fixed(est.unit_cost, 2)
  let eff_cost_str = format_fixed(est.effective_unit_cost, 2)
  let eff_weight_str = format_fixed(est.effective_model_weight_g, 1)
  let margin_pct = format_margin_pct(est.margin_ratio)
  let leftover_str = format_fixed(est.leftover_after_max_g, 1)

  buf.write_string(
    "材料: \{est.material_name} (\{format_fixed(est.density_g_cm3, 2)} g/cm³, \{format_fixed(est.diameter_mm, 2)}mm, \{format_fixed(est.grams_per_meter, 2)} g/m)\n",
  )
  buf.write_string(
    "剩余线材: \{net_str}g，约 \{len_approx} 米（精确 \{len_exact} 米）\n",
  )
  buf.write_string(
    "单件耗材成本: 约 \{unit_cost_str} \{currency}（含余量 \{eff_weight_str}g 约 \{eff_cost_str} \{currency}）\n",
  )
  if est.can_print {
    buf.write_string(
      "剩余可打: \{est.max_printable_count} 个（含 \{margin_pct}% 余量，打完剩余约 \{leftover_str}g）\n",
    )
  } else {
    let shortage_str = format_fixed(est.shortage_for_one_g, 1)
    buf.write_string(
      "剩余可打: 0 个（不足一件，含 \{margin_pct}% 余量还差约 \{shortage_str}g）\n",
    )
  }
  buf.write_string(
    "满卷 1kg 参考可打: \{est.full_spool_count} 个（含 \{margin_pct}% 余量）",
  )
  buf.to_string()
}

///|
/// Format a `PrintEstimate` as a concise English report.
pub fn format_estimate_en(
  est : PrintEstimate,
  currency~ : String = "CNY",
) -> String {
  let buf = StringBuilder()
  let net_str = format_compact_weight(est.net_weight_g)
  let len_approx = format_fixed(est.remaining_length_m, 0)
  let len_exact = format_fixed(est.remaining_length_m, 1)
  let unit_cost_str = format_fixed(est.unit_cost, 2)
  let eff_cost_str = format_fixed(est.effective_unit_cost, 2)
  let eff_weight_str = format_fixed(est.effective_model_weight_g, 1)
  let margin_pct = format_margin_pct(est.margin_ratio)
  let leftover_str = format_fixed(est.leftover_after_max_g, 1)

  buf.write_string(
    "Material: \{est.material_name} (\{format_fixed(est.density_g_cm3, 2)} g/cm^3, \{format_fixed(est.diameter_mm, 2)} mm, \{format_fixed(est.grams_per_meter, 2)} g/m)\n",
  )
  buf.write_string(
    "Remaining filament: \{net_str} g (~\{len_approx} m, exact \{len_exact} m)\n",
  )
  buf.write_string(
    "Unit filament cost: ~\{unit_cost_str} \{currency} (with \{margin_pct}% margin: \{eff_weight_str} g, ~\{eff_cost_str} \{currency})\n",
  )
  if est.can_print {
    buf.write_string(
      "Printable count: \{est.max_printable_count} parts (with \{margin_pct}% margin, ~\{leftover_str} g leftover)\n",
    )
  } else {
    let shortage_str = format_fixed(est.shortage_for_one_g, 1)
    buf.write_string(
      "Printable count: 0 parts (insufficient for 1 part; short by ~\{shortage_str} g with \{margin_pct}% margin)\n",
    )
  }
  buf.write_string(
    "Full 1 kg spool capacity: \{est.full_spool_count} parts (with \{margin_pct}% margin)",
  )
  buf.to_string()
}

///|
fn json_escape(text : String) -> String {
  let buf = StringBuilder()
  for ch in text {
    if ch == '"' {
      buf.write_string("\\\"")
    } else if ch == '\\' {
      buf.write_string("\\\\")
    } else if ch == '\n' {
      buf.write_string("\\n")
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
/// Serialize a `PrintEstimate` as a JSON object string without external dependencies.
pub fn format_estimate_json(est : PrintEstimate) -> String {
  let can_print_str = if est.can_print { "true" } else { "false" }
  let buf = StringBuilder()
  buf.write_string("{\n")
  buf.write_string("  \"material\": \"\{json_escape(est.material_name)}\",\n")
  buf.write_string("  \"diameter_mm\": \{format_fixed(est.diameter_mm, 2)},\n")
  buf.write_string(
    "  \"density_g_cm3\": \{format_fixed(est.density_g_cm3, 2)},\n",
  )
  buf.write_string(
    "  \"grams_per_meter\": \{format_fixed(est.grams_per_meter, 4)},\n",
  )
  buf.write_string(
    "  \"net_weight_g\": \{format_fixed(est.net_weight_g, 2)},\n",
  )
  buf.write_string(
    "  \"remaining_length_m\": \{format_fixed(est.remaining_length_m, 2)},\n",
  )
  buf.write_string(
    "  \"model_weight_g\": \{format_fixed(est.model_weight_g, 2)},\n",
  )
  buf.write_string(
    "  \"effective_model_weight_g\": \{format_fixed(est.effective_model_weight_g, 2)},\n",
  )
  buf.write_string("  \"unit_cost\": \{format_fixed(est.unit_cost, 4)},\n")
  buf.write_string(
    "  \"effective_unit_cost\": \{format_fixed(est.effective_unit_cost, 4)},\n",
  )
  buf.write_string(
    "  \"margin_ratio\": \{format_fixed(est.margin_ratio, 4)},\n",
  )
  buf.write_string("  \"max_printable_count\": \{est.max_printable_count},\n")
  buf.write_string("  \"can_print\": \{can_print_str},\n")
  buf.write_string(
    "  \"shortage_for_one_g\": \{format_fixed(est.shortage_for_one_g, 2)},\n",
  )
  buf.write_string(
    "  \"leftover_after_max_g\": \{format_fixed(est.leftover_after_max_g, 2)},\n",
  )
  buf.write_string("  \"full_spool_count\": \{est.full_spool_count}\n")
  buf.write_string("}")
  buf.to_string()
}

///|
/// Format all built-in 1.75 mm material presets table in Chinese.
pub fn format_materials_table_zh() -> String {
  let buf = StringBuilder()
  buf.write_string(
    "| 材料 | 密度 (g/cm³) | 线径 (mm) | 每米重量 (g/m) | 1kg 长度 (m) |\n",
  )
  buf.write_string(
    "|------|--------------|-----------|----------------|--------------|\n",
  )
  for mat in all_materials() {
    let gpm = match grams_per_meter(mat) {
      Ok(v) => format_fixed(v, 2)
      Err(_) => "-"
    }
    let len = match length_per_kg_m(mat) {
      Ok(v) => "约 " + format_fixed(v, 0)
      Err(_) => "-"
    }
    buf.write_string(
      "| \{mat.name} | \{format_fixed(mat.density_g_cm3, 2)} | \{format_fixed(mat.diameter_mm, 2)} | \{gpm} | \{len} |\n",
    )
  }
  buf.to_string()
}

///|
/// Format all built-in 1.75 mm material presets table in English.
pub fn format_materials_table_en() -> String {
  let buf = StringBuilder()
  buf.write_string(
    "| Material | Density (g/cm^3) | Diameter (mm) | Weight/m (g/m) | 1kg Length (m) |\n",
  )
  buf.write_string(
    "|----------|------------------|---------------|----------------|----------------|\n",
  )
  for mat in all_materials() {
    let gpm = match grams_per_meter(mat) {
      Ok(v) => format_fixed(v, 2)
      Err(_) => "-"
    }
    let len = match length_per_kg_m(mat) {
      Ok(v) => "~" + format_fixed(v, 0)
      Err(_) => "-"
    }
    buf.write_string(
      "| \{mat.name} | \{format_fixed(mat.density_g_cm3, 2)} | \{format_fixed(mat.diameter_mm, 2)} | \{gpm} | \{len} |\n",
    )
  }
  buf.to_string()
}

///|
/// Format a multi-part `IterationPlan` as a Chinese report.
pub fn format_iteration_plan_zh(
  plan : IterationPlan,
  currency~ : String = "元",
) -> String {
  let buf = StringBuilder()
  let margin_pct = format_margin_pct(plan.margin_ratio)
  buf.write_string(
    "多零件打样迭代清单（\{plan.material_name}，共 \{plan.part_count} 件，余量 \{margin_pct}%）：\n",
  )
  for part in plan.parts {
    buf.write_string("  - \{part.label}: \{format_fixed(part.weight_g, 1)}g\n")
  }
  buf.write_string(
    "模型总净重: \{format_fixed(plan.total_raw_weight_g, 1)}g | 含余量总耗材: \{format_fixed(plan.total_effective_weight_g, 1)}g（约 \{format_fixed(plan.total_effective_length_m, 1)} 米）\n",
  )
  buf.write_string(
    "本轮预估总成本: 约 \{format_fixed(plan.total_raw_cost, 2)} \{currency}（含余量约 \{format_fixed(plan.total_effective_cost, 2)} \{currency}）\n",
  )
  if plan.enough_filament {
    buf.write_string(
      "当前剩余 \{format_compact_weight(plan.net_weight_g)}g: 足够打完本组迭代，打完剩余约 \{format_fixed(plan.remaining_after_weight_g, 1)}g（约 \{format_fixed(plan.remaining_after_length_m, 1)} 米）\n",
    )
  } else {
    buf.write_string(
      "当前剩余 \{format_compact_weight(plan.net_weight_g)}g: 不足，还差约 \{format_fixed(plan.shortage_weight_g, 1)}g\n",
    )
  }
  buf.write_string("建议准备 1kg 料卷数: \{plan.spools_needed} 卷")
  buf.to_string()
}

///|
/// Format a multi-part `IterationPlan` as an English report.
pub fn format_iteration_plan_en(
  plan : IterationPlan,
  currency~ : String = "CNY",
) -> String {
  let buf = StringBuilder()
  let margin_pct = format_margin_pct(plan.margin_ratio)
  buf.write_string(
    "Multi-part Prototyping Plan (\{plan.material_name}, \{plan.part_count} parts, \{margin_pct}% margin):\n",
  )
  for part in plan.parts {
    buf.write_string("  - \{part.label}: \{format_fixed(part.weight_g, 1)} g\n")
  }
  buf.write_string(
    "Total raw mass: \{format_fixed(plan.total_raw_weight_g, 1)} g | Effective mass: \{format_fixed(plan.total_effective_weight_g, 1)} g (~\{format_fixed(plan.total_effective_length_m, 1)} m)\n",
  )
  buf.write_string(
    "Estimated cost: ~\{format_fixed(plan.total_raw_cost, 2)} \{currency} (with margin: ~\{format_fixed(plan.total_effective_cost, 2)} \{currency})\n",
  )
  if plan.enough_filament {
    buf.write_string(
      "Spool remaining (\{format_compact_weight(plan.net_weight_g)} g): SUFFICIENT; ~\{format_fixed(plan.remaining_after_weight_g, 1)} g (~\{format_fixed(plan.remaining_after_length_m, 1)} m) left after print\n",
    )
  } else {
    buf.write_string(
      "Spool remaining (\{format_compact_weight(plan.net_weight_g)} g): INSUFFICIENT; short by ~\{format_fixed(plan.shortage_weight_g, 1)} g\n",
    )
  }
  buf.write_string("1 kg spools needed: \{plan.spools_needed}")
  buf.to_string()
}

///|
/// Serialize a multi-part `IterationPlan` as a JSON object string.
pub fn format_iteration_plan_json(plan : IterationPlan) -> String {
  let enough_str = if plan.enough_filament { "true" } else { "false" }
  let buf = StringBuilder()
  buf.write_string("{\n")
  buf.write_string("  \"material\": \"\{json_escape(plan.material_name)}\",\n")
  buf.write_string("  \"part_count\": \{plan.part_count},\n")
  buf.write_string("  \"parts\": [\n")
  let mut idx = 0
  while idx < plan.parts.length() {
    let p = plan.parts[idx]
    let comma = if idx + 1 < plan.parts.length() { "," } else { "" }
    buf.write_string(
      "    {\"label\": \"\{json_escape(p.label)}\", \"weight_g\": \{format_fixed(p.weight_g, 2)}}\{comma}\n",
    )
    idx = idx + 1
  }
  buf.write_string("  ],\n")
  buf.write_string(
    "  \"net_weight_g\": \{format_fixed(plan.net_weight_g, 2)},\n",
  )
  buf.write_string(
    "  \"total_raw_weight_g\": \{format_fixed(plan.total_raw_weight_g, 2)},\n",
  )
  buf.write_string(
    "  \"total_effective_weight_g\": \{format_fixed(plan.total_effective_weight_g, 2)},\n",
  )
  buf.write_string(
    "  \"total_effective_length_m\": \{format_fixed(plan.total_effective_length_m, 2)},\n",
  )
  buf.write_string(
    "  \"total_raw_cost\": \{format_fixed(plan.total_raw_cost, 4)},\n",
  )
  buf.write_string(
    "  \"total_effective_cost\": \{format_fixed(plan.total_effective_cost, 4)},\n",
  )
  buf.write_string(
    "  \"margin_ratio\": \{format_fixed(plan.margin_ratio, 4)},\n",
  )
  buf.write_string("  \"enough_filament\": \{enough_str},\n")
  buf.write_string(
    "  \"remaining_after_weight_g\": \{format_fixed(plan.remaining_after_weight_g, 2)},\n",
  )
  buf.write_string(
    "  \"remaining_after_length_m\": \{format_fixed(plan.remaining_after_length_m, 2)},\n",
  )
  buf.write_string(
    "  \"shortage_weight_g\": \{format_fixed(plan.shortage_weight_g, 2)},\n",
  )
  buf.write_string("  \"spools_needed\": \{plan.spools_needed}\n")
  buf.write_string("}")
  buf.to_string()
}

///|
/// Format a `CalcError` into a human-readable Chinese error message.
pub fn format_error_zh(err : CalcError) -> String {
  match err {
    InvalidDensity(v) => "无效的材料密度: \{v}（必须大于 0）"
    InvalidDiameter(v) => "无效的线径: \{v} mm（必须大于 0）"
    NegativeWeight(field, v) => "参数 \{field} 不能为负数: \{v}"
    NegativePrice(v) => "线材单价不能为负数: \{v}"
    InvalidMargin(v) => "余量比例不能为负数: \{v}"
    NonPositiveModelWeight(v) => "模型克重必须大于 0: \{v}"
    EmptySpoolExceedsGross(gross, tare) =>
      "线轴总重 (\{format_fixed(gross, 1)}g) 小于空轴重 (\{format_fixed(tare, 1)}g)"
    NonPositiveCount(n) => "打印数量必须大于 0: \{n}"
    InvalidSpoolCapacity(v) => "单卷额定净重必须大于 0: \{v}"
    EmptyPartsList => "多零件清单不能为空"
    UnknownMaterial(name) =>
      "未知材料预设: \{name}（支持 PLA / PETG / ABS / TPU / PLA-CF / PETG-HF / ASA）"
  }
}

///|
/// Format a `CalcError` into a human-readable English error message.
pub fn format_error_en(err : CalcError) -> String {
  match err {
    InvalidDensity(v) => "invalid material density: \{v} (must be > 0)"
    InvalidDiameter(v) => "invalid filament diameter: \{v} mm (must be > 0)"
    NegativeWeight(field, v) => "parameter \{field} cannot be negative: \{v}"
    NegativePrice(v) => "filament price cannot be negative: \{v}"
    InvalidMargin(v) => "margin ratio cannot be negative: \{v}"
    NonPositiveModelWeight(v) => "model weight must be > 0: \{v}"
    EmptySpoolExceedsGross(gross, tare) =>
      "gross spool weight (\{format_fixed(gross, 1)} g) is less than tare weight (\{format_fixed(tare, 1)} g)"
    NonPositiveCount(n) => "print count must be > 0: \{n}"
    InvalidSpoolCapacity(v) => "nominal spool weight must be > 0: \{v}"
    EmptyPartsList => "parts list cannot be empty"
    UnknownMaterial(name) =>
      "unknown material preset: \{name} (supported: PLA, PETG, ABS, TPU, PLA-CF, PETG-HF, ASA)"
  }
}
