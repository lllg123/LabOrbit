///|
async test "compile and resolution errors stop before tests" {
  for
    pair in [
      ("Error: [4000]", "compile_error"),
      ("Failed to resolve dependencies", "dependency_conflict"),
    ] {
    let (log, want) = pair
    let (phase, reason) = execute(1000, _ => (1, log))
    assert_eq(phase, "check")
    assert_eq(reason, want)
  }
}

///|
async test "test phase distinguishes timeout, failure, empty suite and success" {
  let (phase, reason) = execute(10, step => {
    if step == "test" {
      @async.sleep(500)
    }
    (0, "")
  })
  assert_eq(phase, "test")
  assert_eq(reason, "run_timeout")
  assert_eq(classify("test", 1, "assertion"), "test_failed")
  assert_eq(classify("test", 0, "Total tests: 0, passed: 0"), "no_tests")
  let (last, ok) = execute(1000, _ => (0, "Total tests: 1, passed: 1"))
  assert_eq(last, "test")
  assert_eq(ok, "passed")
}
