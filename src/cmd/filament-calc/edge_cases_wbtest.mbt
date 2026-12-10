///|
fn long_digit_string(ch : String, count : Int32) -> String {
  let buf = StringBuilder()
  let mut i = 0
  while i < count {
    buf.write_string(ch)
    i = i + 1
  }
  buf.to_string()
}

///|
fn assert_parse_some(result : Double?, expected : Double) -> Unit raise {
  match result {
    Some(v) =>
      if v != expected {
        @test.fail("expected Some(\{expected}), got Some(\{v})")
      }
    None => @test.fail("expected Some(\{expected}), got None")
  }
}

///|
fn assert_parse_none(result : Double?) -> Unit raise {
  match result {
    None => ()
    Some(v) => @test.fail("expected None, got Some(\{v})")
  }
}

///|
test "parse_non_negative_double rejects malformed and non-finite inputs" {
  assert_parse_some(parse_non_negative_double("0"), 0.0)
  assert_parse_some(parse_non_negative_double(".5"), 0.5)
  assert_parse_some(parse_non_negative_double("5."), 5.0)
  assert_parse_none(parse_non_negative_double(""))
  assert_parse_none(parse_non_negative_double("."))
  assert_parse_none(parse_non_negative_double("1.2.3"))
  assert_parse_none(parse_non_negative_double("-10"))
  assert_parse_none(parse_non_negative_double("1e5"))
  // A 400-digit string accumulates to Infinity; must be rejected, not leaked.
  assert_parse_none(parse_non_negative_double(long_digit_string("9", 400)))
}

///|
test "parse_positive_int enforces positive integers without Int32 overflow" {
  assert_eq(parse_positive_int("12345"), Some(12345))
  assert_eq(parse_positive_int("007"), Some(7))
  assert_eq(parse_positive_int("0"), None)
  assert_eq(parse_positive_int("-1"), None)
  assert_eq(parse_positive_int(""), None)
  assert_eq(parse_positive_int("1.5"), None)
  assert_eq(parse_positive_int(long_digit_string("9", 40)), None)
}

///|
test "parse_margin_percent accepts 0, 100%, and rejects negatives and junk" {
  assert_parse_some(parse_margin_percent("0"), 0.0)
  assert_parse_some(parse_margin_percent("0%"), 0.0)
  assert_parse_some(parse_margin_percent("100"), 100.0)
  assert_parse_some(parse_margin_percent("100%"), 100.0)
  assert_parse_some(parse_margin_percent("10.5%"), 10.5)
  assert_parse_none(parse_margin_percent(""))
  assert_parse_none(parse_margin_percent("%"))
  assert_parse_none(parse_margin_percent("-5"))
  assert_parse_none(parse_margin_percent("10%%"))
}

///|
test "CLI margin and gross boundary flags parse or fail cleanly" {
  match parse_args(["--margin", "0"]) {
    Ok(opts) => assert_true(opts.margin_percent == 0.0)
    Err(msg) => @test.fail(msg)
  }
  match parse_args(["--margin", "100%"]) {
    Ok(opts) => assert_true(opts.margin_percent == 100.0)
    Err(msg) => @test.fail(msg)
  }
  match parse_args(["--margin", "-10"]) {
    Err(msg) => assert_true(msg.contains("non-negative percentage"))
    Ok(_) => @test.fail("expected error for --margin -10")
  }
  match parse_args(["--gross", "-10"]) {
    Err(msg) => assert_true(msg.contains("non-negative number"))
    Ok(_) => @test.fail("expected error for --gross -10")
  }
  match parse_args(["--gross", ""]) {
    Err(msg) => assert_true(msg.contains("non-negative number"))
    Ok(_) => @test.fail("expected error for empty --gross")
  }
  match parse_args(["--gross", "1.2.3"]) {
    Err(msg) => assert_true(msg.contains("non-negative number"))
    Ok(_) => @test.fail("expected error for --gross 1.2.3")
  }
  match parse_args(["--gross", long_digit_string("9", 400)]) {
    Err(msg) => assert_true(msg.contains("non-negative number"))
    Ok(_) => @test.fail("expected error for overflowing --gross")
  }
}

///|
test "repeated flags use last-wins semantics instead of erroring" {
  match parse_args(["--gross", "500", "--gross", "600"]) {
    Ok(opts) =>
      match opts.gross_weight_g {
        Some(v) => assert_true(v == 600.0)
        None => @test.fail("expected last --gross to win")
      }
    Err(msg) => @test.fail(msg)
  }
  match parse_args(["--margin", "0", "--margin", "100%"]) {
    Ok(opts) => assert_true(opts.margin_percent == 100.0)
    Err(msg) => @test.fail(msg)
  }
}

///|
test "0% and 100% margins produce coherent printable counts" {
  match
    parse_args([
      "--remaining", "400", "--model", "38", "--price", "69", "--margin", "0",
    ]) {
    Ok(opts) =>
      match execute(opts) {
        Ok(out) => {
          assert_true(out.contains("剩余可打: 10 个"))
          assert_true(out.contains("0% 余量"))
        }
        Err(msg) => @test.fail(msg)
      }
    Err(msg) => @test.fail(msg)
  }
  match
    parse_args([
      "--remaining", "400", "--model", "38", "--price", "69", "--margin", "100%",
    ]) {
    Ok(opts) =>
      match execute(opts) {
        Ok(out) => {
          assert_true(out.contains("剩余可打: 5 个"))
          assert_true(out.contains("100% 余量"))
        }
        Err(msg) => @test.fail(msg)
      }
    Err(msg) => @test.fail(msg)
  }
}
