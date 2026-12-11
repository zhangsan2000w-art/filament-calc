///|
fn run_estimate(form : WebForm) -> Result[String, String] {
  resolve_input(form).bind(fn(input) {
    @lib.estimate(input)
    .map(fn(estimate) { @lib.format_estimate_zh(estimate) })
    .map_err(@lib.format_error_zh)
  })
}

///|
fn run_iterations(form : WebForm) -> Result[String, String] {
  resolve_input(form).bind(fn(input) {
    plan_parts(input, form.parts).map(fn(plan) {
      @lib.format_iteration_plan_zh(plan)
    })
  })
}

///|
test "web material selector exposes all seven built-in presets" {
  let names = web_material_names()
  assert_eq(names.length(), 7)
  assert_true(names.contains("PLA"))
  assert_true(names.contains("PETG"))
  assert_true(names.contains("ABS"))
  assert_true(names.contains("TPU"))
  assert_true(names.contains("PLA-CF"))
  assert_true(names.contains("PETG-HF"))
  assert_true(names.contains("ASA"))
}

///|
test "render_material_options builds one option per preset and marks selection" {
  let html = render_material_options("PLA-CF")
  assert_true(html.contains("<option value=\"PLA\""))
  assert_true(
    html.contains("<option value=\"PLA-CF\" selected>PLA-CF</option>"),
  )
  assert_true(html.contains("<option value=\"ASA\""))
}

///|
test "demo form estimate reproduces the Bambu A1 reference numbers" {
  match run_estimate(demo_form()) {
    Ok(text) => {
      assert_true(text.contains("材料: PLA"))
      assert_true(text.contains("400g"))
      assert_true(text.contains("约 134 米"))
      assert_true(text.contains("9 个"))
      assert_true(text.contains("23 个"))
    }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "switching material to PLA-CF is reflected in the estimate report" {
  let form = { ..demo_form(), material: "PLA-CF", }
  match run_estimate(form) {
    Ok(text) => {
      assert_true(text.contains("PLA-CF"))
      assert_true(text.contains("1.29 g/cm³"))
      // Denser filament: fewer remaining meters than PLA's 134.
      assert_true(text.contains("约 129 米"))
    }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "remaining net weight field overrides gross and tare" {
  let form = { ..demo_form(), remaining: "400", gross: "", tare: "999", }
  match run_estimate(form) {
    Ok(text) => {
      assert_true(text.contains("400g"))
      assert_true(text.contains("约 134 米"))
    }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "margin field accepts a trailing percent sign" {
  let form = { ..demo_form(), margin: "10%", }
  match run_estimate(form) {
    Ok(text) => assert_true(text.contains("含 10% 余量"))
    Err(msg) => @test.fail(msg)
  }
}

///|
test "iteration mode reports enough filament for the demo mouse-shell set" {
  match run_iterations(demo_form()) {
    Ok(text) => {
      assert_true(text.contains("多零件打样迭代清单"))
      assert_true(text.contains("共 3 件"))
      assert_true(text.contains("top: 22.0g"))
      assert_true(text.contains("bottom: 16.0g"))
      assert_true(text.contains("wheel: 4.0g"))
      assert_true(text.contains("足够打完本组迭代"))
    }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "iteration mode reports the shortage when the spool is nearly empty" {
  let form = { ..demo_form(), remaining: "30", }
  match run_iterations(form) {
    Ok(text) => {
      assert_true(text.contains("不足"))
      assert_true(text.contains("还差约"))
    }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "plain weight list gets automatic part labels" {
  let form = { ..demo_form(), parts: "22,16,4", }
  match run_iterations(form) {
    Ok(text) => {
      assert_true(text.contains("零件 #1: 22.0g"))
      assert_true(text.contains("零件 #3: 4.0g"))
    }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "malformed numeric fields produce clean Chinese form errors" {
  match run_estimate({ ..demo_form(), gross: "abc", }) {
    Err(msg) =>
      assert_true(msg.contains("线轴总重需要一个非负数字"))
    Ok(_) => @test.fail("expected error for gross=abc")
  }
  match run_estimate({ ..demo_form(), price: "-5", }) {
    Err(msg) =>
      assert_true(msg.contains("线材单价需要一个非负数字"))
    Ok(_) => @test.fail("expected error for price=-5")
  }
  match run_estimate({ ..demo_form(), margin: "1.2.3", }) {
    Err(msg) =>
      assert_true(msg.contains("余量百分比需要一个非负数字"))
    Ok(_) => @test.fail("expected error for margin=1.2.3")
  }
}

///|
test "empty or malformed parts lists are rejected with guidance" {
  match run_iterations({ ..demo_form(), parts: "", }) {
    Err(msg) => assert_true(msg.contains("请填写至少一个零件克重"))
    Ok(_) => @test.fail("expected error for empty parts")
  }
  match run_iterations({ ..demo_form(), parts: "top:22,,wheel:4", }) {
    Err(msg) => assert_true(msg.contains("多零件清单包含空条目"))
    Ok(_) => @test.fail("expected error for empty entry")
  }
  match run_iterations({ ..demo_form(), parts: "top:0", }) {
    Err(msg) => assert_true(msg.contains("零件克重必须是正数"))
    Ok(_) => @test.fail("expected error for zero weight")
  }
}

///|
test "unknown material surfaces the core library error message" {
  match run_estimate({ ..demo_form(), material: "NYLON", }) {
    Err(msg) => assert_true(msg.contains("未知材料预设"))
    Ok(_) => @test.fail("expected error for NYLON")
  }
}

///|
test "tare heavier than gross surfaces the core library validation error" {
  match run_estimate({ ..demo_form(), gross: "200", tare: "250", }) {
    Err(msg) => assert_true(msg.contains("线轴总重"))
    Ok(_) => @test.fail("expected error for tare > gross")
  }
}
