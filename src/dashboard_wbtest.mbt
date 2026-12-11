///|
test "spool fill preserves the net percentage and bounds the gauge arc" {
  @test.assert_eq(spool_fill(0.0), { percent: 0.0, gauge_percent: 0.0, })
  @test.assert_eq(spool_fill(400.0), { percent: 40.0, gauge_percent: 40.0, })
  @test.assert_eq(spool_fill(1250.0), { percent: 125.0, gauge_percent: 100.0, })
}

///|
test "estimate and iteration statuses distinguish one job from a repeat" {
  let input = EstimateInput::bambu_a1_demo()
  let parts : Array[IterationPart] = [{ label: "top", weight_g: 38.0, }]
  let cases : Array[(Double, FilamentStatus)] = [
    (0.0, Insufficient),
    (41.7, Insufficient),
    (41.8, Tight),
    (83.5, Tight),
    (83.6, Sufficient),
  ]
  for case in cases {
    let (net, status) = case
    let estimate = estimate({
      ..input,
      gross_weight_g: net,
      tare_weight_g: 0.0,
    })
    let plan = plan_iterations(
      input.material,
      parts,
      net,
      0.0,
      input.price_per_kg,
    )
    @test.assert_eq(
      estimate.map(fn(value) { value.filament_status() }),
      Ok(status),
    )
    @test.assert_eq(plan.map(fn(value) { value.filament_status() }), Ok(status))
  }
}

///|
test "part shares include per-part waste and switch basis for a shortage" {
  let parts : Array[IterationPart] = [
    { label: "top", weight_g: 20.0, },
    { label: "wheel", weight_g: 10.0, },
  ]
  let cases = [
    (100.0, 24.0, 13.0, 63.0),
    (0.0, 64.864864865, 35.135135135, 0.0),
  ]
  for case in cases {
    let (net, top_share, wheel_share, remaining_share) = case
    let breakdown = plan_iterations(
      material_pla(),
      parts,
      net,
      0.0,
      69.0,
      extra_waste_per_part_g=2.0,
    ).bind(fn(plan) { plan.breakdown() })
    match breakdown {
      Err(err) => @test.fail(format_error_en(err))
      Ok(chart) => {
        @test.assert_eq(chart.parts.length(), 2)
        @test.assert_eq(chart.parts[0].label, "top")
        assert_approx(chart.parts[0].effective_weight_g, 24.0, 1.0e-9)
        assert_approx(chart.parts[0].percent, top_share, 1.0e-9)
        assert_approx(chart.parts[1].percent, wheel_share, 1.0e-9)
        assert_approx(chart.remaining_percent, remaining_share, 1.0e-9)
      }
    }
  }
}

///|
test "the seven length comparison bars use the longest preset as full scale" {
  match compare_material_lengths() {
    Err(err) => @test.fail(format_error_en(err))
    Ok(chart) => {
      @test.assert_eq(chart.length(), 7)
      let abs = chart[2]
      @test.assert_eq(abs.name, "ABS")
      @test.assert_eq(abs.percent_of_longest, 100.0)
      assert_approx(abs.length_m, 399.8, 0.2)
      assert_approx(chart[0].length_m, 335.3, 0.2)
      assert_approx(chart[0].percent_of_longest, 83.870967742, 1.0e-9)
    }
  }
}
