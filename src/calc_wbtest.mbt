///|
fn assert_approx(
  actual : Double,
  expected : Double,
  tol : Double,
) -> Unit raise {
  let diff = (actual - expected).abs()
  if diff > tol {
    @test.fail("expected \{expected} ± \{tol}, got \{actual} (diff=\{diff})")
  }
}

///|
test "builtin 1.75mm material presets match README g/m and 1kg length" {
  let expected : Array[(MaterialSpec, Double, Double)] = [
    (material_pla(), 2.98, 335.3),
    (material_petg(), 3.05, 327.4),
    (material_abs(), 2.50, 399.8),
    (material_tpu(), 2.91, 343.6),
  ]
  for item in expected {
    let (mat, exp_gpm, exp_len) = item
    match grams_per_meter(mat) {
      Ok(gpm) => assert_approx(gpm, exp_gpm, 0.01)
      Err(err) => @test.fail("unexpected error: \{format_error_en(err)}")
    }
    match length_per_kg_m(mat) {
      Ok(len) => assert_approx(len, exp_len, 0.2)
      Err(err) => @test.fail("unexpected error: \{format_error_en(err)}")
    }
  }
}

///|
test "material_by_name is case-insensitive and rejects unknown materials" {
  match material_by_name("pla") {
    Ok(mat) => @test.assert_eq(mat, material_pla())
    Err(_) => @test.fail("expected PLA")
  }
  match material_by_name("  Petg ") {
    Ok(mat) => @test.assert_eq(mat, material_petg())
    Err(_) => @test.fail("expected PETG")
  }
  match material_by_name("ABS") {
    Ok(mat) => @test.assert_eq(mat, material_abs())
    Err(_) => @test.fail("expected ABS")
  }
  match material_by_name("tPu") {
    Ok(mat) => @test.assert_eq(mat, material_tpu())
    Err(_) => @test.fail("expected TPU")
  }
  match material_by_name("PA-CF") {
    Err(UnknownMaterial(name)) => @test.assert_eq(name, "PA-CF")
    _ => @test.fail("expected UnknownMaterial error")
  }
}

///|
test "Bambu Lab A1 mouse shell prototyping scenario matches exact figures" {
  let input = EstimateInput::bambu_a1_demo()
  match estimate(input) {
    Ok(est) => {
      @test.assert_eq(est.material_name, "PLA")
      assert_approx(est.net_weight_g, 400.0, 1.0e-9)
      assert_approx(est.remaining_length_m, 134.1134, 0.01)
      assert_approx(est.unit_cost, 2.622, 1.0e-6)
      assert_approx(est.effective_model_weight_g, 41.8, 1.0e-9)
      assert_approx(est.effective_unit_cost, 2.8842, 1.0e-6)
      @test.assert_eq(est.max_printable_count, 9)
      assert_true(est.can_print)
      assert_approx(est.shortage_for_one_g, 0.0, 1.0e-9)
      assert_approx(est.leftover_after_max_g, 23.8, 1.0e-6)
      @test.assert_eq(est.full_spool_count, 23)
    }
    Err(err) => @test.fail("demo estimate failed: \{format_error_en(err)}")
  }
}

///|
test "bidirectional weight <-> length round-trip invariant" {
  let materials : Array[MaterialSpec] = [
    material_pla(),
    material_petg(),
    material_abs(),
    material_tpu(),
    material_pla().with_diameter(WIDE_DIAMETER_MM),
  ]
  for mat in materials {
    let original_g = 400.0
    let len_m = match weight_to_length_m(original_g, mat) {
      Ok(v) => v
      Err(_) => {
        @test.fail("weight_to_length_m failed")
        0.0
      }
    }
    let back_g = match length_to_weight_g(len_m, mat) {
      Ok(v) => v
      Err(_) => {
        @test.fail("length_to_weight_g failed")
        0.0
      }
    }
    assert_approx(back_g, original_g, 1.0e-9)
  }
}

///|
test "boundary: remaining filament insufficient for one piece" {
  // 280g gross - 250g empty spool = 30g remaining; 38g model + 10% margin = 41.8g needed
  let input = EstimateInput::new(
    material_pla(),
    280.0,
    38.0,
    69.0,
    tare_weight_g=250.0,
    margin_ratio=0.10,
  )
  match estimate(input) {
    Ok(est) => {
      assert_approx(est.net_weight_g, 30.0, 1.0e-9)
      @test.assert_eq(est.max_printable_count, 0)
      assert_false(est.can_print)
      assert_approx(est.shortage_for_one_g, 11.8, 1.0e-6)
      assert_approx(est.leftover_after_max_g, 30.0, 1.0e-6)
    }
    Err(err) => @test.fail("unexpected error: \{format_error_en(err)}")
  }
}

///|
test "boundary: zero remaining filament and zero price are valid" {
  // Spool weighed at exact tare weight (250g gross, 250g tare -> 0g net)
  let input = EstimateInput::new(
    material_petg(),
    250.0,
    25.0,
    0.0,
    tare_weight_g=250.0,
    margin_ratio=0.0,
  )
  match estimate(input) {
    Ok(est) => {
      assert_approx(est.net_weight_g, 0.0, 1.0e-9)
      assert_approx(est.remaining_length_m, 0.0, 1.0e-9)
      assert_approx(est.unit_cost, 0.0, 1.0e-9)
      @test.assert_eq(est.max_printable_count, 0)
      assert_false(est.can_print)
      assert_approx(est.shortage_for_one_g, 25.0, 1.0e-9)
    }
    Err(err) => @test.fail("unexpected error: \{format_error_en(err)}")
  }
}

///|
test "boundary: exact multiple avoids floating-point off-by-one" {
  // 4 * (38.0 * 1.10) = 167.2g should yield exactly 4 printable parts with 0g leftover
  match
    estimate_from_net(material_pla(), 167.2, 38.0, 69.0, margin_ratio=0.10) {
    Ok(est) => {
      @test.assert_eq(est.max_printable_count, 4)
      assert_approx(est.leftover_after_max_g, 0.0, 1.0e-9)
    }
    Err(err) => @test.fail("unexpected error: \{format_error_en(err)}")
  }
}

///|
test "validation errors for zero model weight, empty spool exceeding gross, and negatives" {
  match estimate_from_net(material_pla(), 400.0, 0.0, 69.0) {
    Err(NonPositiveModelWeight(v)) => assert_approx(v, 0.0, 1.0e-9)
    _ => @test.fail("expected NonPositiveModelWeight")
  }
  match net_weight_from_spool(200.0, 250.0) {
    Err(EmptySpoolExceedsGross(g, t)) => {
      assert_approx(g, 200.0, 1.0e-9)
      assert_approx(t, 250.0, 1.0e-9)
    }
    _ => @test.fail("expected EmptySpoolExceedsGross")
  }
  match net_weight_from_spool_clamped(200.0, 250.0) {
    Ok(v) => assert_approx(v, 0.0, 1.0e-9)
    Err(_) => @test.fail("expected clamped 0.0")
  }
  match unit_cost(38.0, -10.0) {
    Err(NegativePrice(_)) => ()
    _ => @test.fail("expected NegativePrice")
  }
  match effective_weight_g(38.0, -0.1) {
    Err(InvalidMargin(_)) => ()
    _ => @test.fail("expected InvalidMargin")
  }
  match material_custom("Bad", 0.0) {
    Err(InvalidDensity(_)) => ()
    _ => @test.fail("expected InvalidDensity")
  }
  match cross_section_mm2(-1.75) {
    Err(InvalidDiameter(_)) => ()
    _ => @test.fail("expected InvalidDiameter")
  }
}

///|
test "batch planning calculates multi-round mouse shell prototyping needs" {
  // 25 iterations * 38g * 1.10 = 1045g -> requires 2 spools of 1kg
  match plan_batch(material_pla(), 38.0, 25, 69.0, margin_ratio=0.10) {
    Ok(plan) => {
      @test.assert_eq(plan.count, 25)
      assert_approx(plan.total_raw_weight_g, 950.0, 1.0e-9)
      assert_approx(plan.total_effective_weight_g, 1045.0, 1.0e-6)
      assert_approx(plan.total_raw_cost, 65.55, 1.0e-6)
      assert_approx(plan.total_effective_cost, 72.105, 1.0e-6)
      @test.assert_eq(plan.spools_needed, 2)
    }
    Err(err) => @test.fail("unexpected batch error: \{format_error_en(err)}")
  }
}

///|
test "formatters produce stable zh, en, and json outputs" {
  match estimate(EstimateInput::bambu_a1_demo()) {
    Ok(est) => {
      let zh = format_estimate_zh(est)
      assert_true(zh.contains("剩余线材: 400g，约 134 米"))
      assert_true(zh.contains("单件耗材成本: 约 2.62 元"))
      assert_true(zh.contains("剩余可打: 9 个（含 10% 余量"))
      let en = format_estimate_en(est)
      assert_true(en.contains("Remaining filament: 400 g (~134 m"))
      assert_true(en.contains("Printable count: 9 parts"))
      let json = format_estimate_json(est)
      assert_true(json.contains("\"material\": \"PLA\""))
      assert_true(json.contains("\"max_printable_count\": 9"))
      assert_true(json.contains("\"can_print\": true"))
    }
    Err(_) => @test.fail("expected demo estimate")
  }
}
