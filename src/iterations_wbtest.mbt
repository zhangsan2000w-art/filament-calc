///|
test "engineering filament presets PLA-CF, PETG-HF, and ASA resolve cleanly" {
  @test.assert_eq(builtin_materials().length(), 4)
  @test.assert_eq(all_materials().length(), 7)
  match material_by_name("pla-cf") {
    Ok(m) => {
      @test.assert_eq(m, material_pla_cf())
      assert_near(m.density_g_cm3, 1.29, 1.0e-9)
    }
    Err(_) => @test.fail("expected PLA-CF")
  }
  match material_by_name("PLACF") {
    Ok(m) => @test.assert_eq(m, material_pla_cf())
    Err(_) => @test.fail("expected PLACF alias")
  }
  match material_by_name("PETG-HF") {
    Ok(m) => {
      @test.assert_eq(m, material_petg_hf())
      assert_near(m.density_g_cm3, 1.28, 1.0e-9)
    }
    Err(_) => @test.fail("expected PETG-HF")
  }
  match material_by_name("petghf") {
    Ok(m) => @test.assert_eq(m, material_petg_hf())
    Err(_) => @test.fail("expected PETGHF alias")
  }
  match material_by_name("asa") {
    Ok(m) => {
      @test.assert_eq(m, material_asa())
      assert_near(m.density_g_cm3, 1.07, 1.0e-9)
    }
    Err(_) => @test.fail("expected ASA")
  }
}

///|
test "plan_iterations computes mouse shell assembly with sufficient filament" {
  // Mouse assembly: top 22g + bottom 16g + wheel 4g = 42g raw;
  // with 10% margin = 46.2g effective; spool 650g - 250g tare = 400g net.
  let parts : Array[IterationPart] = [
    { label: "上盖", weight_g: 22.0, },
    { label: "底壳", weight_g: 16.0, },
    { label: "滚轮架", weight_g: 4.0, },
  ]
  match
    plan_iterations(
      material_pla(),
      parts,
      650.0,
      250.0,
      69.0,
      margin_ratio=0.10,
    ) {
    Ok(plan) => {
      @test.assert_eq(plan.part_count, 3)
      assert_near(plan.net_weight_g, 400.0, 1.0e-9)
      assert_near(plan.total_raw_weight_g, 42.0, 1.0e-9)
      assert_near(plan.total_effective_weight_g, 46.2, 1.0e-6)
      assert_near(plan.total_raw_cost, 2.898, 1.0e-6)
      assert_near(plan.total_effective_cost, 3.1878, 1.0e-6)
      assert_true(plan.enough_filament)
      assert_near(plan.remaining_after_weight_g, 353.8, 1.0e-6)
      assert_near(plan.shortage_weight_g, 0.0, 1.0e-9)
      @test.assert_eq(plan.spools_needed, 1)
    }
    Err(err) => @test.fail("unexpected error: \{format_error_en(err)}")
  }
}

///|
test "plan_iterations reports shortage and multi-spool requirement accurately" {
  let parts : Array[IterationPart] = [
    { label: "Shell A", weight_g: 600.0, },
    { label: "Shell B", weight_g: 450.0, },
  ]
  // 1050g raw * 1.10 = 1155g effective; 650g - 250g = 400g net -> short by 755g, needs 2 spools
  match
    plan_iterations(
      material_pla_cf(),
      parts,
      650.0,
      250.0,
      129.0,
      margin_ratio=0.10,
    ) {
    Ok(plan) => {
      assert_false(plan.enough_filament)
      assert_near(plan.remaining_after_weight_g, 0.0, 1.0e-9)
      assert_near(plan.remaining_after_length_m, 0.0, 1.0e-9)
      assert_near(plan.shortage_weight_g, 755.0, 1.0e-6)
      @test.assert_eq(plan.spools_needed, 2)
    }
    Err(err) => @test.fail("unexpected error: \{format_error_en(err)}")
  }
}

///|
test "plan_iterations rejects empty parts list and non-positive part weights" {
  match plan_iterations(material_pla(), [], 650.0, 250.0, 69.0) {
    Err(EmptyPartsList) => ()
    _ => @test.fail("expected EmptyPartsList")
  }
  let bad_parts : Array[IterationPart] = [{ label: "Zero", weight_g: 0.0, }]
  match plan_iterations(material_pla(), bad_parts, 650.0, 250.0, 69.0) {
    Err(NonPositiveModelWeight(_)) => ()
    _ => @test.fail("expected NonPositiveModelWeight")
  }
}

///|
test "iteration plan formatters produce valid zh, en, and json outputs" {
  let parts : Array[IterationPart] = [
    { label: "top", weight_g: 22.0, },
    { label: "bottom", weight_g: 16.0, },
    { label: "wheel", weight_g: 4.0, },
  ]
  match plan_iterations(material_asa(), parts, 650.0, 250.0, 89.0) {
    Ok(plan) => {
      let zh = format_iteration_plan_zh(plan)
      assert_true(zh.contains("多零件打样迭代清单（ASA，共 3 件"))
      assert_true(zh.contains("足够打完本组迭代"))
      let en = format_iteration_plan_en(plan)
      assert_true(en.contains("Multi-part Prototyping Plan (ASA, 3 parts"))
      assert_true(en.contains("SUFFICIENT"))
      let json = format_iteration_plan_json(plan)
      assert_true(json.contains("\"material\": \"ASA\""))
      assert_true(json.contains("\"part_count\": 3"))
      assert_true(json.contains("\"enough_filament\": true"))
      assert_true(json.contains("\"label\": \"top\""))
    }
    Err(err) => @test.fail("unexpected error: \{format_error_en(err)}")
  }
}
