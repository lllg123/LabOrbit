///|
test "failing starter overrides passing checks in the classroom report" {
  let s = classroom()
  let facts = @laborbit.Snapshot::new(
    device_id="d",
    room="A",
    seat="01",
    os="Windows",
    observed_at_ms=90UL,
    moon=Available("0.1.1"),
    workspace=Directory,
  )
  for
    pair in [
      ("compile_error", "fail"),
      ("test_failed", "fail"),
      ("run_timeout", "unknown"),
      ("passed", "pass"),
    ] {
    let (reason, status) = pair
    let receipt = s.starter_receipt(facts, "test", reason)
    assert_true(receipt is { "status": String(actual), .. } && actual == status)
    let summary = s.aggregate(Map([("report", receipt.stringify())]))
    assert_true(
      summary is { "seats": [{ "status": String(value), .. }], .. } &&
      value == status,
    )
  }
}
