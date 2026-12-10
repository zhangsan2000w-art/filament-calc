// Web entry for FilamentCalc (Track C: browser interactive calculator demo).
//
// Architecture rule (AGENTS.md, library-first): every calculation is performed
// by the `@lib` core library. This file only contains form-field parsing,
// report selection, and an ultra-thin `extern "js"` DOM read/write layer.
// No formula or business logic lives in HTML or JavaScript.

///|
/// Raw string values of the browser form, one field per input element.
struct WebForm {
  material : String
  gross : String
  tare : String
  remaining : String
  model : String
  price : String
  margin : String
  extra_waste : String
  parts : String
}

///|
/// Bambu Lab A1 mouse-shell prototyping demo values, mirrored from
/// `@lib.EstimateInput::bambu_a1_demo()` plus an example multi-part list.
fn demo_form() -> WebForm {
  {
    material: "PLA",
    gross: "650",
    tare: "250",
    remaining: "",
    model: "38",
    price: "69",
    margin: "10",
    extra_waste: "",
    parts: "top:22,bottom:16,wheel:4",
  }
}

///|
/// The seven built-in material preset names offered by the material selector.
fn web_material_names() -> Array[String] {
  let names : Array[String] = []
  for mat in @lib.all_materials() {
    names.push(mat.name)
  }
  names
}

///|
/// Render the material `<select>` options HTML from the core library presets.
fn render_material_options(selected : String) -> String {
  let buf = StringBuilder()
  for name in web_material_names() {
    let attr = if name == selected { " selected" } else { "" }
    buf.write_string("<option value=\"\{name}\"\{attr}>\{name}</option>")
  }
  buf.to_string()
}

///|
/// Parse a non-negative decimal string; rejects junk, negatives, and values
/// that accumulate to a non-finite number. (Same grammar as the CLI parser.)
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
    if value - value != 0.0 {
      None
    } else {
      Some(value)
    }
  }
}

///|
/// Parse a margin percentage, tolerating a trailing `%` (e.g. `10` or `10%`).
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
/// Read an optional numeric form field, falling back to `default` when blank.
fn field_or(
  raw : String,
  default : Double,
  label : String,
) -> Result[Double, String] {
  let text = raw.trim().to_owned()
  if text.length() == 0 {
    return Ok(default)
  }
  match parse_non_negative_double(text) {
    Some(v) => Ok(v)
    None => Err("\{label}需要一个非负数字（当前输入: \{text}）")
  }
}

///|
/// Split `text` on every occurrence of `sep`.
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
/// Parse the multi-part ledger field: `22,16,4` or `top:22,bottom:16,wheel:4`.
fn parse_parts_spec(raw : String) -> Result[Array[@lib.IterationPart], String] {
  let trimmed = raw.trim().to_owned()
  if trimmed.length() == 0 {
    return Err(
      "请填写至少一个零件克重（例如 22,16,4 或 top:22,bottom:16,wheel:4）",
    )
  }
  let tokens = split_char(trimmed, ',')
  let out : Array[@lib.IterationPart] = []
  let mut idx = 1
  for token in tokens {
    let item = token.trim().to_owned()
    if item.length() == 0 {
      return Err("多零件清单包含空条目")
    }
    let pieces = split_char(item, ':')
    let (label, weight_text) = if pieces.length() == 1 {
      ("零件 #\{idx}", pieces[0].trim().to_owned())
    } else if pieces.length() == 2 {
      let lbl = pieces[0].trim().to_owned()
      let final_lbl = if lbl.length() == 0 { "零件 #\{idx}" } else { lbl }
      (final_lbl, pieces[1].trim().to_owned())
    } else {
      return Err("多零件清单条目格式无效: \{item}")
    }
    match parse_non_negative_double(weight_text) {
      Some(w) if w > 0.0 => out.push({ label, weight_g: w, })
      _ => return Err("零件克重必须是正数: \{item}")
    }
    idx = idx + 1
  }
  Ok(out)
}

///|
/// Resolve the material selector value to a core-library `MaterialSpec`.
fn resolve_web_material(name : String) -> Result[@lib.MaterialSpec, String] {
  let trimmed = name.trim().to_owned()
  let key = if trimmed.length() == 0 { "PLA" } else { trimmed }
  match @lib.material_by_name(key) {
    Ok(spec) => Ok(spec)
    Err(err) => Err(@lib.format_error_zh(err))
  }
}

///|
/// Resolve the shared spool/price/margin fields used by both modes.
fn resolve_common_fields(
  form : WebForm,
) -> Result[(Double, Double, Double, Double, Double, Double), String] {
  let tare_default = match field_or(form.tare, 250.0, "空轴重") {
    Ok(v) => v
    Err(msg) => return Err(msg)
  }
  let remaining_text = form.remaining.trim().to_owned()
  let gross_g = if remaining_text.length() == 0 {
    match field_or(form.gross, 650.0, "线轴总重") {
      Ok(v) => v
      Err(msg) => return Err(msg)
    }
  } else {
    match parse_non_negative_double(remaining_text) {
      Some(v) => v
      None =>
        return Err(
          "剩余净重需要一个非负数字（当前输入: \{remaining_text}）",
        )
    }
  }
  let tare_g = if remaining_text.length() == 0 { tare_default } else { 0.0 }
  let model_g = match field_or(form.model, 38.0, "模型克重") {
    Ok(v) => v
    Err(msg) => return Err(msg)
  }
  let price = match field_or(form.price, 69.0, "线材单价") {
    Ok(v) => v
    Err(msg) => return Err(msg)
  }
  let margin_text = form.margin.trim().to_owned()
  let margin_pct = if margin_text.length() == 0 {
    10.0
  } else {
    match parse_margin_percent(margin_text) {
      Some(v) => v
      None =>
        return Err(
          "余量百分比需要一个非负数字（当前输入: \{margin_text}）",
        )
    }
  }
  let extra = match field_or(form.extra_waste, 0.0, "单次固定损耗") {
    Ok(v) => v
    Err(msg) => return Err(msg)
  }
  Ok((gross_g, tare_g, model_g, price, margin_pct / 100.0, extra))
}

///|
/// Single-spool estimate mode: parse the form, call `@lib.estimate`, and
/// render the Chinese report. All math happens inside the core library.
fn run_estimate(form : WebForm) -> Result[String, String] {
  let mat = match resolve_web_material(form.material) {
    Ok(m) => m
    Err(msg) => return Err(msg)
  }
  let (gross_g, tare_g, model_g, price, margin_ratio, extra) = match
    resolve_common_fields(form) {
    Ok(v) => v
    Err(msg) => return Err(msg)
  }
  let input : @lib.EstimateInput = {
    material: mat,
    gross_weight_g: gross_g,
    tare_weight_g: tare_g,
    model_weight_g: model_g,
    price_per_kg: price,
    margin_ratio,
    extra_waste_per_print_g: extra,
  }
  match @lib.estimate(input) {
    Ok(est) => Ok(@lib.format_estimate_zh(est))
    Err(err) => Err(@lib.format_error_zh(err))
  }
}

///|
/// Multi-part iteration ledger mode: parse the parts field, call
/// `@lib.plan_iterations`, and render the Chinese report.
fn run_iterations(form : WebForm) -> Result[String, String] {
  let mat = match resolve_web_material(form.material) {
    Ok(m) => m
    Err(msg) => return Err(msg)
  }
  let parts = match parse_parts_spec(form.parts) {
    Ok(list) => list
    Err(msg) => return Err(msg)
  }
  let (gross_g, tare_g, _, price, margin_ratio, extra) = match
    resolve_common_fields(form) {
    Ok(v) => v
    Err(msg) => return Err(msg)
  }
  match
    @lib.plan_iterations(
      mat,
      parts,
      gross_g,
      tare_g,
      price,
      margin_ratio~,
      extra_waste_per_part_g=extra,
    ) {
    Ok(plan) => Ok(@lib.format_iteration_plan_zh(plan))
    Err(err) => Err(@lib.format_error_zh(err))
  }
}

// ---------------------------------------------------------------------------
// Ultra-thin JS DOM layer: only element reads/writes and event binding.
// ---------------------------------------------------------------------------

///|
extern "js" fn js_dom_ready() -> Bool =
  #| function() {
  #|   return typeof document !== "undefined" &&
  #|     typeof document.getElementById === "function"
  #| }

///|
extern "js" fn js_read_field(id : String) -> String =
  #| function(id) {
  #|   var el = document.getElementById(id)
  #|   if (!el) { return "" }
  #|   return el.value == null ? "" : String(el.value)
  #| }

///|
extern "js" fn js_write_field(id : String, value : String) -> Unit =
  #| function(id, value) {
  #|   var el = document.getElementById(id)
  #|   if (el) { el.value = value }
  #| }

///|
extern "js" fn js_write_html(id : String, html : String) -> Unit =
  #| function(id, html) {
  #|   var el = document.getElementById(id)
  #|   if (el) { el.innerHTML = html }
  #| }

///|
extern "js" fn js_write_output(text : String) -> Unit =
  #| function(text) {
  #|   var el = document.getElementById("output")
  #|   if (el) { el.textContent = text }
  #| }

///|
extern "js" fn js_bind_click(id : String, handler : () -> Unit) -> Unit =
  #| function(id, handler) {
  #|   var el = document.getElementById(id)
  #|   if (el) { el.addEventListener("click", function() { handler() }) }
  #| }

///|
/// Read every form field from the DOM into a `WebForm`.
fn collect_form() -> WebForm {
  {
    material: js_read_field("material"),
    gross: js_read_field("gross"),
    tare: js_read_field("tare"),
    remaining: js_read_field("remaining"),
    model: js_read_field("model"),
    price: js_read_field("price"),
    margin: js_read_field("margin"),
    extra_waste: js_read_field("extra"),
    parts: js_read_field("parts"),
  }
}

///|
/// Render a pure-layer result into the output panel.
fn show_result(result : Result[String, String]) -> Unit {
  match result {
    Ok(text) => js_write_output(text)
    Err(msg) => js_write_output("错误: \{msg}")
  }
}

///|
/// One-click Bambu Lab A1 demo: fill every field, then run the estimate.
fn handle_demo() -> Unit {
  let form = demo_form()
  js_write_html("material", render_material_options(form.material))
  js_write_field("gross", form.gross)
  js_write_field("tare", form.tare)
  js_write_field("remaining", form.remaining)
  js_write_field("model", form.model)
  js_write_field("price", form.price)
  js_write_field("margin", form.margin)
  js_write_field("extra", form.extra_waste)
  js_write_field("parts", form.parts)
  show_result(run_estimate(form))
}

///|
fn init {
  if js_dom_ready() {
    js_write_html("material", render_material_options("PLA"))
    js_bind_click("btn-estimate", fn() {
      show_result(run_estimate(collect_form()))
    })
    js_bind_click("btn-parts", fn() {
      show_result(run_iterations(collect_form()))
    })
    js_bind_click("btn-demo", handle_demo)
    js_write_output(
      "点击「拓竹 A1 演示」一键填入示例并开始计算。",
    )
  }
}

///|
fn main {
  if js_dom_ready() {
    return
  }
  println("FilamentCalc Web 演示入口")
  println("请先构建: moon build --target js --release --deny-warn")
  println(
    "再用浏览器打开 examples/web/index.html（或用本地静态服务器预览，详见 examples/web/README.md）",
  )
}
