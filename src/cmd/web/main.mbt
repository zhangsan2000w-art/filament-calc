// Web entry for FilamentCalc (Track C: browser interactive calculator demo).
//
// Architecture rule (AGENTS.md, library-first): every calculation is performed
// by the `@lib` core library. This file parses form fields and presents the
// results via an ultra-thin `extern "js"` DOM read/write layer.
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
  let tare_default = match field_or(form.tare, 250.0, "料盘重量") {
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
fn resolve_input(form : WebForm) -> Result[@lib.EstimateInput, String] {
  let mat = match resolve_web_material(form.material) {
    Ok(m) => m
    Err(msg) => return Err(msg)
  }
  let (gross_g, tare_g, model_g, price, margin_ratio, extra) = match
    resolve_common_fields(form) {
    Ok(v) => v
    Err(msg) => return Err(msg)
  }
  Ok({
    material: mat,
    gross_weight_g: gross_g,
    tare_weight_g: tare_g,
    model_weight_g: model_g,
    price_per_kg: price,
    margin_ratio,
    extra_waste_per_print_g: extra,
  })
}

///|
fn plan_parts(
  input : @lib.EstimateInput,
  spec : String,
) -> Result[@lib.IterationPlan, String] {
  let parts = match parse_parts_spec(spec) {
    Ok(list) => list
    Err(msg) => return Err(msg)
  }
  @lib.plan_iterations(
    input.material,
    parts,
    input.gross_weight_g,
    input.tare_weight_g,
    input.price_per_kg,
    margin_ratio=input.margin_ratio,
    extra_waste_per_part_g=input.extra_waste_per_print_g,
  ).map_err(format_web_error)
}

///|
fn format_web_error(err : @lib.CalcError) -> String {
  let message = @lib.format_error_zh(err)
  match err {
    @lib.EmptySpoolExceedsGross(_, _) =>
      message.replace(old="空轴重", new="料盘重量")
    _ => message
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
extern "js" fn js_write_text(id : String, text : String) -> Unit =
  #| function(id, text) {
  #|   var el = document.getElementById(id)
  #|   if (el) { el.textContent = text }
  #| }

///|
extern "js" fn js_set_attr(id : String, name : String, value : String) -> Unit =
  #| function(id, name, value) {
  #|   var el = document.getElementById(id)
  #|   if (el && typeof el.setAttribute === "function") { el.setAttribute(name, value) }
  #| }

///|
extern "js" fn js_bind(
  id : String,
  event : String,
  handler : () -> Unit,
) -> Unit =
  #| function(id, event, handler) {
  #|   var el = document.getElementById(id)
  #|   if (el) { el.addEventListener(event, function() { handler() }) }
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
fn status_display(status : @lib.FilamentStatus?) -> (String, String) {
  match status {
    Some(@lib.Sufficient) => ("sufficient", "充足")
    Some(@lib.Tight) => ("tight", "紧张")
    Some(@lib.Insufficient) => ("insufficient", "不足")
    None => ("neutral", "待计算")
  }
}

///|
fn render_estimate_kpis(estimate : @lib.PrintEstimate?) -> Unit {
  let (cost, effective_cost, count, full_count, status) = match estimate {
    Some(est) =>
      (
        @lib.format_fixed(est.unit_cost, 2),
        @lib.format_fixed(est.effective_unit_cost, 2),
        est.max_printable_count.to_string(),
        est.full_spool_count.to_string(),
        Some(est.filament_status()),
      )
    None => ("—", "—", "—", "—", None)
  }
  let (state, label) = status_display(status)
  js_write_text("kpi-cost", cost)
  js_write_text("kpi-effective-cost", effective_cost)
  js_write_text("kpi-count", count)
  js_write_text("kpi-full-count", full_count)
  js_write_text("kpi-status", label)
  js_set_attr("kpi-status", "data-state", state)
}

///|
fn render_spool(
  reading : (Double, Double)?,
  status : @lib.FilamentStatus?,
  job : String,
) -> Unit {
  let (weight, length, percent, arc) = match reading {
    Some((net_g, length_m)) => {
      let fill = @lib.spool_fill(net_g)
      (
        @lib.format_fixed(net_g, 1),
        @lib.format_fixed(length_m, 1),
        "\{@lib.format_fixed(fill.percent, 1)}%",
        @lib.format_fixed(fill.gauge_percent, 6),
      )
    }
    None => ("—", "—", "—", "0")
  }
  let (state, label) = status_display(status)
  js_write_text("kpi-weight", weight)
  js_write_text("kpi-length", length)
  js_write_text("spool-percent", percent)
  js_write_text("spool-weight", weight)
  js_write_text("spool-job", job)
  js_write_text("spool-status", label)
  js_set_attr("spool-gauge", "data-state", state)
  js_set_attr("spool-arc", "stroke-dasharray", "\{arc} 100")
}

///|
fn render_material_comparison(selected : String) -> Unit {
  let materials = match @lib.compare_material_lengths() {
    Ok(materials) => materials
    Err(err) => {
      js_write_text("material-chart", @lib.format_error_zh(err))
      return
    }
  }
  let html = StringBuilder()
  for material in materials {
    let name = material.name
    let value = @lib.format_fixed(material.length_m, 1)
    let width = @lib.format_fixed(material.percent_of_longest, 6)
    let current = if name == selected { " aria-current=\"true\"" } else { "" }
    html.write_string(
      "<li\{current}><span>\{name}</span><span class=\"bar-track\" aria-hidden=\"true\"><span style=\"width:\{width}%\"></span></span><span class=\"material-length\">\{value} m</span></li>",
    )
  }
  js_write_html("material-chart", html.to_string())
}

///|
fn escape_html_text(text : String) -> String {
  let html = StringBuilder()
  for ch in text {
    match ch {
      '&' => html.write_string("&amp;")
      '<' => html.write_string("&lt;")
      '>' => html.write_string("&gt;")
      _ => html.write_char(ch)
    }
  }
  html.to_string()
}

///|
fn render_iteration_notice(note : String) -> Unit {
  js_write_text("iteration-note", note)
  js_write_text("iteration-bar", "")
  js_write_text("iteration-key", "")
}

///|
fn append_iteration_share(
  bar : StringBuilder,
  key : StringBuilder,
  label : String,
  weight_g : Double,
  percent : Double,
  remaining~ : Bool = false,
) -> Unit {
  let class = if remaining { " class=\"remaining-share\"" } else { "" }
  let width = @lib.format_fixed(percent, 6)
  let weight = @lib.format_fixed(weight_g, 1)
  let share = @lib.format_fixed(percent, 2)
  bar.write_string("<span\{class} style=\"width:\{width}%\"></span>")
  key.write_string(
    "<li\{class}><span class=\"swatch\" aria-hidden=\"true\"></span><span class=\"part-name\">\{escape_html_text(label)}</span><span class=\"part-value\">\{weight} g · \{share}%</span></li>",
  )
}

///|
fn render_iteration(plan : @lib.IterationPlan) -> Unit {
  let breakdown = match plan.breakdown() {
    Ok(breakdown) => breakdown
    Err(err) => {
      render_iteration_notice(@lib.format_error_zh(err))
      return
    }
  }
  let note = if plan.enough_filament {
    "以当前料卷净重为基准，零件克重含余量与损耗。"
  } else {
    let shortage = @lib.format_fixed(plan.shortage_weight_g, 1)
    "还差 \{shortage} g。占比以本组所需总克重为基准。"
  }
  let bar = StringBuilder()
  let key = StringBuilder()
  for part in breakdown.parts {
    append_iteration_share(
      bar,
      key,
      part.label,
      part.effective_weight_g,
      part.percent,
    )
  }
  append_iteration_share(
    bar,
    key,
    "打完剩余",
    plan.remaining_after_weight_g,
    breakdown.remaining_percent,
    remaining=true,
  )
  js_write_text("iteration-note", note)
  js_write_html("iteration-bar", bar.to_string())
  js_write_html("iteration-key", key.to_string())
}

///|
fn show_report(result : Result[String, String]) -> Unit {
  match result {
    Ok(report) => {
      js_write_text("form-error", "")
      js_write_text("output", report)
    }
    Err(msg) => {
      js_write_text("form-error", msg)
      js_write_text("output", "错误: \{msg}")
    }
  }
}

///|
fn refresh_dashboard(form : WebForm, parts_mode : Bool) -> Unit {
  let job = if parts_mode { "当前零件组" } else { "当前模型" }
  js_set_attr("btn-estimate", "aria-pressed", (!parts_mode).to_string())
  js_set_attr("btn-parts", "aria-pressed", parts_mode.to_string())
  render_material_comparison(form.material)
  let input = match resolve_input(form) {
    Ok(input) => input
    Err(msg) => {
      render_estimate_kpis(None)
      render_spool(None, None, job)
      render_iteration_notice("修正参数后可查看零件占比。")
      show_report(Err(msg))
      return
    }
  }
  let estimate = @lib.estimate(input)
  render_estimate_kpis(estimate.to_option())
  if parts_mode {
    match plan_parts(input, form.parts) {
      Ok(plan) => {
        let reading = @lib.weight_to_length_m(plan.net_weight_g, input.material)
          .map(fn(length) { (plan.net_weight_g, length) })
          .to_option()
        render_spool(reading, Some(plan.filament_status()), job)
        render_iteration(plan)
        show_report(Ok(@lib.format_iteration_plan_zh(plan)))
      }
      Err(msg) => {
        let reading = estimate
          .map(fn(est) { (est.net_weight_g, est.remaining_length_m) })
          .to_option()
        render_spool(reading, None, job)
        render_iteration_notice("修正参数后可查看零件占比。")
        show_report(Err(msg))
      }
    }
  } else {
    render_iteration_notice(
      "选择「多零件迭代」查看本轮耗材分配。",
    )
    match estimate {
      Ok(est) => {
        render_spool(
          Some((est.net_weight_g, est.remaining_length_m)),
          Some(est.filament_status()),
          job,
        )
        show_report(Ok(@lib.format_estimate_zh(est)))
      }
      Err(err) => {
        render_spool(None, None, job)
        show_report(Err(format_web_error(err)))
      }
    }
  }
}

///|
fn fill_demo() -> Unit {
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
}

///|
fn bind_tare_preset(
  id : String,
  label : String,
  preset : @lib.SpoolPreset,
  refresh : () -> Unit,
) -> Unit {
  let weight = @lib.format_fixed(preset.tare_weight_g, 0)
  js_write_text(id, "\{label} · \{weight} g")
  js_bind(id, "click", fn() {
    js_write_field("tare", weight)
    refresh()
  })
}

///|
fn init {
  if js_dom_ready() {
    let mut parts_mode = false
    let refresh = fn() { refresh_dashboard(collect_form(), parts_mode) }
    js_write_text(
      "material-diameter",
      @lib.format_fixed(@lib.DEFAULT_DIAMETER_MM, 2),
    )
    js_bind("btn-estimate", "click", fn() {
      parts_mode = false
      refresh()
    })
    js_bind("btn-parts", "click", fn() {
      parts_mode = true
      refresh()
    })
    js_bind("btn-demo", "click", fn() {
      parts_mode = false
      fill_demo()
      refresh()
    })
    for
      id in [
        "material", "gross", "tare", "remaining", "model", "price", "margin", "extra",
        "parts",
      ] {
      js_bind(id, "input", refresh)
      js_bind(id, "change", refresh)
    }
    bind_tare_preset(
      "tare-bambu",
      "拓竹复用盘",
      @lib.spool_bambu_reusable(),
      refresh,
    )
    bind_tare_preset(
      "tare-cardboard",
      "纸盘",
      @lib.spool_cardboard(),
      refresh,
    )
    bind_tare_preset(
      "tare-plastic",
      "通用塑料盘",
      @lib.spool_generic_plastic(),
      refresh,
    )
    fill_demo()
    refresh()
    js_set_attr("load-note", "hidden", "")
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
