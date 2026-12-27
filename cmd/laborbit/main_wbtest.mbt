///|
test "no arguments and both help flags print usage" {
  for args in [[], ["-h"], ["--help"]] {
    let (code, text) = run(args[:])
    assert_eq(code, 0)
    assert_true(text.contains("Usage: laborbit"))
  }
}

///|
test "reject unknown commands and trailing arguments" {
  for args in [["missing"], ["--help", "extra"]] {
    let (code, _) = run(args[:])
    assert_eq(code, 2)
  }
}
