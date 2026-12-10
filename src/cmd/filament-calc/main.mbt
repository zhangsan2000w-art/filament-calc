///|
struct CliOptions {
  material : String
  density : Double?
  diameter : Double?
  gross_weight_g : Double?
  tare_weight_g : Double
  remaining_weight_g : Double?
  model_weight_g : Double?
  price_per_kg : Double
  margin_percent : Double
  extra_waste_g : Double
  batch_count : Int32?
  parts : Array[@lib.IterationPart]?
  lang : String
  json : Bool
  demo : Bool
  list_materials : Bool
  help : Bool
}

///|
fn default_options() -> CliOptions {
  {
    material: "PLA",
    density: None,
    diameter: None,
    gross_weight_g: None,
    tare_weight_g: 250.0,
    remaining_weight_g: None,
    model_weight_g: None,
    price_per_kg: 69.0,
    margin_percent: 10.0,
    extra_waste_g: 0.0,
    batch_count: None,
    parts: None,
    lang: "zh",
    json: false,
    demo: false,
    list_materials: false,
    help: false,
  }
}

///|
fn parse_non_negative_double(raw : String) -> Double? {
  let text = raw.trim().to_owned()
  if text.length() == 0 {
    return None
  }
  let mut int_part = 0.0
  let mut frac_part = 0.0
  let mut frac_scale = 1.0
  let mut seen_dot = false
  let mut seen_digit = false
  for ch in text {
    let code = ch.to_int()
    if code >= 48 && code <= 57 {
      seen_digit = true
      let digit = (code - 48).to_double()
      if seen_dot {
        frac_scale = frac_scale * 10.0
        frac_part = frac_part + digit / frac_scale
      } else {
        int_part = int_part * 10.0 + digit
      }
    } else if ch == '.' && !seen_dot {
      seen_dot = true
    } else {
      return None
    }
  }
  if !seen_digit {
    None
  } else {
    let value = int_part + frac_part
    // A very long digit string can accumulate to +/-Infinity; reject it here so
    // callers surface a clean parse error instead of leaking a non-finite value.
    if value - value != 0.0 {
      None
    } else {
      Some(value)
    }
  }
}

///|
fn parse_positive_int(raw : String) -> Int32? {
  let text = raw.trim().to_owned()
  if text.length() == 0 {
    return None
  }
  let mut value = 0
  for ch in text {
    let code = ch.to_int()
    if code < 48 || code > 57 || value > 1000000 {
      return None
    }
    value = value * 10 + (code - 48)
  }
  if value > 0 {
    Some(value)
  } else {
    None
  }
}

///|
fn parse_margin_percent(raw : String) -> Double? {
  let trimmed = raw.trim().to_owned()
  let cleaned = if trimmed.has_suffix("%") {
    let buf = StringBuilder()
    let len = trimmed.length()
    let mut i = 0
    for ch in trimmed {
      if i + 1 < len {
        buf.write_char(ch)
      }
      i = i + 1
    }
    buf.to_string()
  } else {
    trimmed
  }
  parse_non_negative_double(cleaned)
}

///|
fn split_char(text : String, sep : Char) -> Array[String] {
  let out : Array[String] = []
  let buf = StringBuilder()
  for ch in text {
    if ch == sep {
      out.push(buf.to_string())
      buf.reset()
    } else {
      buf.write_char(ch)
    }
  }
  out.push(buf.to_string())
  out
}

///|
fn parse_parts_spec(raw : String) -> Result[Array[@lib.IterationPart], String] {
  let trimmed = raw.trim().to_owned()
  if trimmed.length() == 0 {
    return Err(
      "--parts requires at least one part weight (e.g. 22,16,4 or top:22,bottom:16)",
    )
  }
  let tokens = split_char(trimmed, ',')
  let out : Array[@lib.IterationPart] = []
  let mut idx = 1
  for token in tokens {
    let item = token.trim().to_owned()
    if item.length() == 0 {
      return Err("--parts contains an empty entry")
    }
    let pieces = split_char(item, ':')
    let (label, weight_text) = if pieces.length() == 1 {
      ("Part #\{idx}", pieces[0].trim().to_owned())
    } else if pieces.length() == 2 {
      let lbl = pieces[0].trim().to_owned()
      let final_lbl = if lbl.length() == 0 { "Part #\{idx}" } else { lbl }
      (final_lbl, pieces[1].trim().to_owned())
    } else {
      return Err("invalid part entry in --parts: \{item}")
    }
    match parse_non_negative_double(weight_text) {
      Some(w) if w > 0.0 => out.push({ label, weight_g: w, })
      _ => return Err("part weight must be a positive number: \{item}")
    }
    idx = idx + 1
  }
  Ok(out)
}

///|
fn option_value(
  args : Array[String],
  index : Int32,
  name : String,
) -> Result[String, String] {
  if index + 1 >= args.length() {
    Err("missing value after \{name}")
  } else {
    Ok(args[index + 1])
  }
}

///|
fn parse_args(args : Array[String]) -> Result[CliOptions, String] {
  if args.length() == 0 {
    let d = default_options()
    return Ok({ ..d, demo: true, })
  }
  let d = default_options()
  let mut material = d.material
  let mut density = d.density
  let mut diameter = d.diameter
  let mut gross_weight_g = d.gross_weight_g
  let mut tare_weight_g = d.tare_weight_g
  let mut remaining_weight_g = d.remaining_weight_g
  let mut model_weight_g = d.model_weight_g
  let mut price_per_kg = d.price_per_kg
  let mut margin_percent = d.margin_percent
  let mut extra_waste_g = d.extra_waste_g
  let mut batch_count = d.batch_count
  let mut parts = d.parts
  let mut lang = d.lang
  let mut json = d.json
  let mut demo = d.demo
  let mut list_materials = d.list_materials
  let mut help = d.help

  let mut i = 0
  while i < args.length() {
    let arg = args[i]
    if arg == "-h" || arg == "--help" {
      help = true
      i = i + 1
    } else if arg == "--demo" {
      demo = true
      i = i + 1
    } else if arg == "--list-materials" {
      list_materials = true
      i = i + 1
    } else if arg == "--json" {
      json = true
      i = i + 1
    } else if arg == "--material" || arg == "-m" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      material = val
      i = i + 2
    } else if arg == "--lang" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      if val != "zh" && val != "en" {
        return Err("--lang must be zh or en")
      }
      lang = val
      i = i + 2
    } else if arg == "--density" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_non_negative_double(val) {
        Some(v) => density = Some(v)
        None => return Err("\{arg} requires a non-negative number")
      }
      i = i + 2
    } else if arg == "--diameter" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_non_negative_double(val) {
        Some(v) => diameter = Some(v)
        None => return Err("\{arg} requires a non-negative number")
      }
      i = i + 2
    } else if arg == "--gross" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_non_negative_double(val) {
        Some(v) => gross_weight_g = Some(v)
        None => return Err("\{arg} requires a non-negative number")
      }
      i = i + 2
    } else if arg == "--tare" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_non_negative_double(val) {
        Some(v) => tare_weight_g = v
        None => return Err("\{arg} requires a non-negative number")
      }
      i = i + 2
    } else if arg == "--remaining" || arg == "-r" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_non_negative_double(val) {
        Some(v) => remaining_weight_g = Some(v)
        None => return Err("\{arg} requires a non-negative number")
      }
      i = i + 2
    } else if arg == "--model" || arg == "-w" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_non_negative_double(val) {
        Some(v) => model_weight_g = Some(v)
        None => return Err("\{arg} requires a non-negative number")
      }
      i = i + 2
    } else if arg == "--price" || arg == "-p" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_non_negative_double(val) {
        Some(v) => price_per_kg = v
        None => return Err("\{arg} requires a non-negative number")
      }
      i = i + 2
    } else if arg == "--margin" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_margin_percent(val) {
        Some(v) => margin_percent = v
        None =>
          return Err(
            "\{arg} requires a non-negative percentage (e.g. 10 or 10%)",
          )
      }
      i = i + 2
    } else if arg == "--extra-waste" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_non_negative_double(val) {
        Some(v) => extra_waste_g = v
        None => return Err("\{arg} requires a non-negative number")
      }
      i = i + 2
    } else if arg == "--batch" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_positive_int(val) {
        Some(v) => batch_count = Some(v)
        None => return Err("\{arg} requires a positive integer")
      }
      i = i + 2
    } else if arg == "--parts" {
      let val = match option_value(args, i, arg) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match parse_parts_spec(val) {
        Ok(parsed) => parts = Some(parsed)
        Err(e) => return Err(e)
      }
      i = i + 2
    } else {
      return Err("unknown option: \{arg}")
    }
  }
  Ok({
    material,
    density,
    diameter,
    gross_weight_g,
    tare_weight_g,
    remaining_weight_g,
    model_weight_g,
    price_per_kg,
    margin_percent,
    extra_waste_g,
    batch_count,
    parts,
    lang,
    json,
    demo,
    list_materials,
    help,
  })
}

///|
fn resolve_material(
  options : CliOptions,
) -> Result[@lib.MaterialSpec, @lib.CalcError] {
  let base = match options.density {
    Some(custom_density) =>
      match
        @lib.material_custom(
          options.material,
          custom_density,
          diameter_mm=options.diameter.unwrap_or(@lib.DEFAULT_DIAMETER_MM),
        ) {
        Ok(spec) => spec
        Err(err) => return Err(err)
      }
    None =>
      match @lib.material_by_name(options.material) {
        Ok(spec) => spec
        Err(err) => return Err(err)
      }
  }
  match options.diameter {
    Some(d) => Ok(base.with_diameter(d))
    None => Ok(base)
  }
}

///|
fn render_help() -> String {
  let buf = StringBuilder()
  buf.write_string("FilamentCalc — 3D 打印耗材计算器 (MoonBit)\n\n")
  buf.write_string(
    "Usage: moon run src/cmd/filament-calc --target js --release -- [options]\n\n",
  )
  buf.write_string("Options:\n")
  buf.write_string(
    "  --demo                  运行拓竹 A1 鼠标外壳打样演示（默认无参时运行）\n",
  )
  buf.write_string(
    "  --list-materials        列出内置材料预设表 (PLA/PETG/ABS/TPU/PLA-CF/PETG-HF/ASA)\n",
  )
  buf.write_string(
    "  -m, --material NAME     材料预设: PLA | PETG | ABS | TPU | PLA-CF | PETG-HF | ASA (默认: PLA)\n",
  )
  buf.write_string("  --density G_CM3         自定义材料密度 (g/cm³)\n")
  buf.write_string(
    "  --diameter MM           自定义线径 (默认: 1.75 mm)\n",
  )
  buf.write_string(
    "  --gross G               线轴总重 (g)，配合 --tare 扣除空轴重\n",
  )
  buf.write_string(
    "  --tare G                空轴重 (g，默认: 250g 拓竹复用料盘)\n",
  )
  buf.write_string(
    "  -r, --remaining G       直接输入剩余净重 (g)，等价于 --tare 0\n",
  )
  buf.write_string("  -w, --model G           模型切片克重 (g)\n")
  buf.write_string(
    "  -p, --price PER_KG      线材单价 (元/kg，默认: 69)\n",
  )
  buf.write_string(
    "  --margin PCT            支撑/废料余量百分比 (默认: 10，即 10%)\n",
  )
  buf.write_string(
    "  --extra-waste G         单次固定冲刷/擦料塔损耗 (g，默认: 0)\n",
  )
  buf.write_string(
    "  --batch N               批量打样规划模式：计算打印 N 件的总耗材与卷数\n",
  )
  buf.write_string(
    "  --parts W1,W2,...       多零件迭代规划模式（如 22,16,4 或 top:22,bottom:16,wheel:4）\n",
  )
  buf.write_string("  --lang zh|en            输出语言 (默认: zh)\n")
  buf.write_string("  --json                  以 JSON 格式输出结果\n")
  buf.write_string("  -h, --help              显示此帮助信息\n")
  buf.to_string()
}

///|
fn execute(options : CliOptions) -> Result[String, String] {
  if options.help {
    return Ok(render_help())
  }
  if options.list_materials {
    return Ok(
      if options.lang == "en" {
        @lib.format_materials_table_en()
      } else {
        @lib.format_materials_table_zh()
      },
    )
  }
  if options.demo &&
    options.gross_weight_g is None &&
    options.remaining_weight_g is None &&
    options.model_weight_g is None &&
    options.batch_count is None &&
    options.parts is None {
    let input = @lib.EstimateInput::bambu_a1_demo()
    match @lib.estimate(input) {
      Ok(est) => {
        if options.json {
          return Ok(@lib.format_estimate_json(est))
        }
        let body = if options.lang == "en" {
          "=== FilamentCalc Demo (Bambu Lab A1 Mouse Shell Prototyping) ===\n" +
          @lib.format_estimate_en(est)
        } else {
          "=== FilamentCalc 演示（拓竹 A1 鼠标外壳打样）===\n" +
          "输入: PLA | 线轴总重 650g（空轴 250g）| 模型 38g | 单价 69 元/kg | 余量 10%\n" +
          "------------------------------------------------------------\n" +
          @lib.format_estimate_zh(est)
        }
        return Ok(body)
      }
      Err(err) =>
        return Err(
          if options.lang == "en" {
            @lib.format_error_en(err)
          } else {
            @lib.format_error_zh(err)
          },
        )
    }
  }

  let mat = match resolve_material(options) {
    Ok(m) => m
    Err(err) =>
      return Err(
        if options.lang == "en" {
          @lib.format_error_en(err)
        } else {
          @lib.format_error_zh(err)
        },
      )
  }

  let model_g = match options.model_weight_g {
    Some(w) => w
    None => 38.0
  }
  let margin_ratio = options.margin_percent / 100.0

  match options.parts {
    Some(part_list) => {
      let (gross_g, tare_g) = match options.remaining_weight_g {
        Some(net) => (net, 0.0)
        None =>
          match options.gross_weight_g {
            Some(g) => (g, options.tare_weight_g)
            None => (650.0, options.tare_weight_g)
          }
      }
      match
        @lib.plan_iterations(
          mat,
          part_list,
          gross_g,
          tare_g,
          options.price_per_kg,
          margin_ratio~,
          extra_waste_per_part_g=options.extra_waste_g,
        ) {
        Ok(plan) =>
          if options.json {
            return Ok(@lib.format_iteration_plan_json(plan))
          } else if options.lang == "en" {
            return Ok(@lib.format_iteration_plan_en(plan))
          } else {
            return Ok(@lib.format_iteration_plan_zh(plan))
          }
        Err(err) =>
          return Err(
            if options.lang == "en" {
              @lib.format_error_en(err)
            } else {
              @lib.format_error_zh(err)
            },
          )
      }
    }
    None => ()
  }

  match options.batch_count {
    Some(count) =>
      match
        @lib.plan_batch(
          mat,
          model_g,
          count,
          options.price_per_kg,
          margin_ratio~,
          extra_waste_per_print_g=options.extra_waste_g,
        ) {
        Ok(plan) => {
          let buf = StringBuilder()
          if options.lang == "en" {
            buf.write_string(
              "Batch Plan (\{plan.material_name} x \{plan.count}):\n",
            )
            buf.write_string(
              "  Raw mass: \{@lib.format_fixed(plan.total_raw_weight_g, 1)} g\n",
            )
            buf.write_string(
              "  Effective mass (with margin): \{@lib.format_fixed(plan.total_effective_weight_g, 1)} g (~\{@lib.format_fixed(plan.total_effective_length_m, 1)} m)\n",
            )
            buf.write_string(
              "  Raw cost: \{@lib.format_fixed(plan.total_raw_cost, 2)} | With margin: \{@lib.format_fixed(plan.total_effective_cost, 2)}\n",
            )
            buf.write_string("  1 kg spools needed: \{plan.spools_needed}")
          } else {
            buf.write_string(
              "批量打样规划（\{plan.material_name} × \{plan.count} 件）：\n",
            )
            buf.write_string(
              "  模型总净重: \{@lib.format_fixed(plan.total_raw_weight_g, 1)}g\n",
            )
            buf.write_string(
              "  含余量总耗材: \{@lib.format_fixed(plan.total_effective_weight_g, 1)}g（约 \{@lib.format_fixed(plan.total_effective_length_m, 1)} 米）\n",
            )
            buf.write_string(
              "  预估总成本: 约 \{@lib.format_fixed(plan.total_raw_cost, 2)} 元（含余量约 \{@lib.format_fixed(plan.total_effective_cost, 2)} 元）\n",
            )
            buf.write_string(
              "  建议准备 1kg 料卷数: \{plan.spools_needed} 卷",
            )
          }
          return Ok(buf.to_string())
        }
        Err(err) =>
          return Err(
            if options.lang == "en" {
              @lib.format_error_en(err)
            } else {
              @lib.format_error_zh(err)
            },
          )
      }
    None => ()
  }

  let (gross_g, tare_g) = match options.remaining_weight_g {
    Some(net) => (net, 0.0)
    None =>
      match options.gross_weight_g {
        Some(g) => (g, options.tare_weight_g)
        None => (650.0, options.tare_weight_g)
      }
  }

  let input : @lib.EstimateInput = {
    material: mat,
    gross_weight_g: gross_g,
    tare_weight_g: tare_g,
    model_weight_g: model_g,
    price_per_kg: options.price_per_kg,
    margin_ratio,
    extra_waste_per_print_g: options.extra_waste_g,
  }
  match @lib.estimate(input) {
    Ok(est) =>
      if options.json {
        Ok(@lib.format_estimate_json(est))
      } else if options.lang == "en" {
        Ok(@lib.format_estimate_en(est))
      } else {
        Ok(@lib.format_estimate_zh(est))
      }
    Err(err) =>
      Err(
        if options.lang == "en" {
          @lib.format_error_en(err)
        } else {
          @lib.format_error_zh(err)
        },
      )
  }
}

///|
fn application_args() -> Array[String] {
  let raw = @env.args()
  if raw.length() >= 2 &&
    (
      raw[0].has_suffix("node") ||
      raw[1].has_suffix(".js") ||
      raw[1].has_suffix(".mjs")
    ) {
    if raw.length() > 2 {
      raw[2:].to_owned()
    } else {
      []
    }
  } else if raw.length() > 1 {
    raw[1:].to_owned()
  } else {
    []
  }
}

///|
fn main {
  let options = match parse_args(application_args()) {
    Ok(opts) => opts
    Err(msg) => {
      println("error: \{msg}")
      println("use --help for usage")
      return
    }
  }
  match execute(options) {
    Ok(output) => println(output)
    Err(msg) => println("error: \{msg}")
  }
}
