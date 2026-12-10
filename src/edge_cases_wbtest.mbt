///|
fn assert_near(actual : Double, expected : Double, tol : Double) -> Unit raise {
  let diff = (actual - expected).abs()
  if diff > tol {
    @test.fail("expected \{expected} ± \{tol}, got \{actual} (diff=\{diff})")
  }
}

///|
/// Every built-in material at both common filament diameters (1.75 mm and 2.85 mm).
fn all_diameter_materials() -> Array[MaterialSpec] {
  let out : Array[MaterialSpec] = []
  for mat in builtin_materials() {
    out.push(mat)
    out.push(mat.with_diameter(WIDE_DIAMETER_MM))
  }
  out
}

///|
test "format_fixed maps NaN and infinities to plain strings, not garbage" {
  assert_eq(format_fixed(0.0 / 0.0, 2), "NaN")
  assert_eq(format_fixed(1.0 / 0.0, 2), "Infinity")
  assert_eq(format_fixed(-1.0 / 0.0, 2), "-Infinity")
}

///|
test "format_fixed never emits a spurious minus sign for -0.0" {
  assert_eq(format_fixed(-0.0, 0), "0")
  assert_eq(format_fixed(-0.0, 2), "0.00")
  assert_eq(format_fixed(-0.0, 6), "0.000000")
}

///|
test "format_fixed keeps fixed decimals for tiny and large in-range values" {
  assert_eq(format_fixed(1.0e-9, 6), "0.000000")
  assert_eq(format_fixed(1.0e-9, 2), "0.00")
  assert_eq(format_fixed(1.0e9, 2), "1000000000.00")
  assert_eq(format_fixed(1.0e15, 0), "1000000000000000")
}

///|
test "format_fixed falls back past the Int64 scaling limit instead of saturating" {
  // 1e19 * 10^decimals exceeds Int64::MAX; the old code saturated to
  // 9223372036854775807 and printed nonsense. It must fall back to to_string().
  assert_eq(format_fixed(1.0e19, 0), "10000000000000000000")
  assert_eq(format_fixed(1.0e19, 2), "10000000000000000000")
  assert_false(format_fixed(1.0e19, 2).contains("9223372036854775807"))
}

///|
test "calc functions reject NaN and +/-Infinity inputs" {
  let mat = material_pla()
  match weight_to_length_m(0.0 / 0.0, mat) {
    Err(_) => ()
    _ => @test.fail("expected error for NaN weight")
  }
  match weight_to_length_m(1.0 / 0.0, mat) {
    Err(_) => ()
    _ => @test.fail("expected error for +Inf weight")
  }
  match weight_to_length_m(-1.0 / 0.0, mat) {
    Err(_) => ()
    _ => @test.fail("expected error for -Inf weight")
  }
  match length_to_weight_g(1.0 / 0.0, mat) {
    Err(_) => ()
    _ => @test.fail("expected error for +Inf length")
  }
  match effective_weight_g(38.0, 1.0 / 0.0) {
    Err(_) => ()
    _ => @test.fail("expected error for +Inf margin")
  }
  match unit_cost(1.0 / 0.0, 69.0) {
    Err(_) => ()
    _ => @test.fail("expected error for +Inf weight")
  }
  match grams_per_meter(mat.with_diameter(1.0 / 0.0)) {
    Err(_) => ()
    _ => @test.fail("expected error for +Inf diameter")
  }
}

///|
test "weight <-> length round-trips for every material at 1.75 and 2.85 mm" {
  let weights : Array[Double] = [0.0, 1.0e-9, 1.0, 30.0, 400.0, 1000.0, 12345.6]
  for mat in all_diameter_materials() {
    for w in weights {
      let len = match weight_to_length_m(w, mat) {
        Ok(v) => v
        Err(err) => {
          @test.fail("weight_to_length_m failed: \{format_error_en(err)}")
          0.0
        }
      }
      let back = match length_to_weight_g(len, mat) {
        Ok(v) => v
        Err(err) => {
          @test.fail("length_to_weight_g failed: \{format_error_en(err)}")
          0.0
        }
      }
      assert_near(back, w, 1.0e-6)
    }
  }
}

///|
test "max_printable_count * effective_weight + leftover == net_weight" {
  let cases : Array[(Double, Double, Double)] = [
    (400.0, 38.0, 0.10),
    (167.2, 38.0, 0.10),
    (30.0, 38.0, 0.10),
    (0.0, 38.0, 0.10),
    (1000.0, 25.0, 0.0),
    (12345.6, 100.0, 0.25),
  ]
  for mat in all_diameter_materials() {
    for (net, model, margin) in cases {
      match estimate_from_net(mat, net, model, 69.0, margin_ratio=margin) {
        Ok(est) => {
          let recomposed = est.max_printable_count.to_double() *
            est.effective_model_weight_g +
            est.leftover_after_max_g
          assert_near(recomposed, est.net_weight_g, 1.0e-6)
        }
        Err(err) =>
          @test.fail("estimate_from_net failed: \{format_error_en(err)}")
      }
    }
  }
}
