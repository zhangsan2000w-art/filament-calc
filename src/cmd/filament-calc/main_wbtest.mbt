///|
test "empty args defaults to Bambu A1 demo" {
  match parse_args([]) {
    Ok(opts) => {
      assert_true(opts.demo)
      match execute(opts) {
        Ok(out) => {
          assert_true(out.contains("拓竹 A1"))
          assert_true(out.contains("剩余线材: 400g，约 134 米"))
          assert_true(out.contains("剩余可打: 9 个"))
        }
        Err(msg) => @test.fail(msg)
      }
    }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "explicit spool weight and model flags compute accurately" {
  let args = [
    "--material", "PETG", "--gross", "750", "--tare", "250", "--model", "40", "--price",
    "80", "--margin", "10%",
  ]
  match parse_args(args) {
    Ok(opts) =>
      match execute(opts) {
        Ok(out) => {
          assert_true(out.contains("PETG"))
          assert_true(out.contains("剩余线材: 500g"))
          assert_true(out.contains("单件耗材成本: 约 3.20 元"))
          // 500 / (40 * 1.1) = 11.36 -> 11
          assert_true(out.contains("剩余可打: 11 个"))
        }
        Err(msg) => @test.fail(msg)
      }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "json and batch modes produce expected output" {
  match
    parse_args([
      "--remaining", "400", "--model", "38", "--price", "69", "--json",
    ]) {
    Ok(opts) =>
      match execute(opts) {
        Ok(out) => {
          assert_true(out.contains("\"net_weight_g\": 400.00"))
          assert_true(out.contains("\"max_printable_count\": 9"))
        }
        Err(msg) => @test.fail(msg)
      }
    Err(msg) => @test.fail(msg)
  }
  match
    parse_args([
      "--material", "PLA", "--model", "38", "--price", "69", "--batch", "25",
    ]) {
    Ok(opts) =>
      match execute(opts) {
        Ok(out) => {
          assert_true(out.contains("批量打样规划"))
          assert_true(out.contains("2 卷"))
        }
        Err(msg) => @test.fail(msg)
      }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "invalid flags and gross < tare surface clean errors" {
  match parse_args(["--unknown"]) {
    Err(msg) => assert_true(msg.contains("unknown option"))
    Ok(_) => @test.fail("expected error")
  }
  match parse_args(["--gross", "200", "--tare", "250", "--model", "38"]) {
    Ok(opts) =>
      match execute(opts) {
        Err(msg) => assert_true(msg.contains("小于空轴重"))
        Ok(_) => @test.fail("expected EmptySpoolExceedsGross error")
      }
    Err(msg) => @test.fail(msg)
  }
}

///|
test "CLI --parts mode supports bare weights, named parts, json, and PLA-CF" {
  match
    parse_args([
      "--material", "PLA-CF", "--gross", "650", "--tare", "250", "--price", "129",
      "--parts", "22,16,4",
    ]) {
    Ok(opts) =>
      match execute(opts) {
        Ok(out) => {
          assert_true(out.contains("PLA-CF"))
          assert_true(out.contains("共 3 件"))
          assert_true(out.contains("42.0g"))
          assert_true(out.contains("足够打完本组迭代"))
        }
        Err(msg) => @test.fail(msg)
      }
    Err(msg) => @test.fail(msg)
  }
  match
    parse_args([
      "--material", "PETG-HF", "--remaining", "400", "--parts", "top:22,bottom:16,wheel:4",
      "--json",
    ]) {
    Ok(opts) =>
      match execute(opts) {
        Ok(out) => {
          assert_true(out.contains("\"material\": \"PETG-HF\""))
          assert_true(out.contains("\"label\": \"top\""))
          assert_true(out.contains("\"total_raw_weight_g\": 42.00"))
          assert_true(out.contains("\"enough_filament\": true"))
        }
        Err(msg) => @test.fail(msg)
      }
    Err(msg) => @test.fail(msg)
  }
  match parse_args(["--parts", "22,0,4"]) {
    Err(msg) => assert_true(msg.contains("positive number"))
    Ok(_) => @test.fail("expected error for zero part weight")
  }
}
