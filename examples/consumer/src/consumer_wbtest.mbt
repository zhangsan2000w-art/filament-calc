///|
test "consumer compares all built-in materials cleanly" {
  let rows = compare_materials_for_shell(400.0, 38.0, 69.0)
  @test.assert_eq(rows.length(), 4)
  // All 4 materials share 400g net / (38g * 1.1) = 9 printable shells,
  // while ABS yields the longest filament length (~160 m) due to lowest density.
  let (pla_name, pla_count, pla_len) = rows[0]
  let (abs_name, abs_count, abs_len) = rows[2]
  @test.assert_eq(pla_name, "PLA")
  @test.assert_eq(pla_count, 9)
  @test.assert_eq(abs_name, "ABS")
  @test.assert_eq(abs_count, 9)
  assert_true(abs_len > pla_len)
}

///|
test "consumer checks next Bambu A1 iteration readiness" {
  match can_finish_next_iteration(650.0, 38.0) {
    Ok(ready) => assert_true(ready)
    Err(_) => @test.fail("expected ready spool")
  }
  match can_finish_next_iteration(280.0, 38.0) {
    Ok(ready) => assert_false(ready)
    Err(_) => @test.fail("expected insufficient but valid spool")
  }
}

///|
test "consumer plans multi-part PLA-CF mouse assembly" {
  match plan_mouse_assembly_pla_cf(650.0, 129.0) {
    Ok(plan) => {
      @test.assert_eq(plan.material_name, "PLA-CF")
      @test.assert_eq(plan.part_count, 3)
      assert_true(plan.enough_filament)
      @test.assert_eq(plan.spools_needed, 1)
    }
    Err(_) => @test.fail("expected valid PLA-CF assembly plan")
  }
}
