///|
async test "no arguments and both help flags print usage" {
  for args in [[], ["-h"], ["--help"]] {
    let (code, text) = run(args[:])
    assert_eq(code, 0)
    assert_true(text.contains("Usage: laborbit"))
  }
}

///|
async test "reject unknown commands and trailing arguments" {
  for args in [["missing"], ["--help", "extra"]] {
    let (code, _) = run(args[:])
    assert_eq(code, 2)
  }
}

///|
async test "inventory requires a file and a valid optional room" {
  for
    args in [
      ["inventory"],
      ["inventory", "--room"],
      ["inventory", "--room", "A"],
      ["inventory", "--room", "", "a.json"],
      ["inventory", "--unknown"],
    ] {
    let (code, _) = run(args[:])
    assert_eq(code, 2)
  }
}

///|
async test "a missing file is a data error with the failing path" {
  let (code, message) = run(["inventory", "missing-inventory-example.json"])
  assert_eq(code, 1)
  assert_true(message.contains("missing-inventory-example.json"))
}
