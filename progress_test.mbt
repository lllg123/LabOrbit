///|
test "out of order and repeated events count the learner once" {
  let s = classroom()
  let start = s.event("twice", "anon", "01", "start").stringify()
  let verified = s.event("twice", "anon", "01", "verified").stringify()
  let done = s.event("twice", "anon", "01", "complete").stringify()
  let roster = Some("[\"anon\",\"other\"]")
  let result = s.progress("twice", roster, [done, verified, start, start, done])
  assert_true(
    result is { "total": 2, "started": 1, "verified": 1, "completed": 1, .. },
  )
  assert_true(
    s.progress("twice", None, [start, done])
    is { "total": Null, "completed": 0, .. },
  )
  assert_true(
    s.progress("twice", Some("[]"), [start]) is { "total": 0, "ignored": 1, .. },
  )
}

///|
test "other lessons and exercises do not count and receipts cannot substitute for events" {
  let s = classroom()
  let start = s.event("twice", "s1", "01", "start").stringify()
  let other = start.replace(old="class", new="yesterday")
  assert_true(
    s.progress("twice", None, [other]) is { "started": 0, "ignored": 1, .. },
  )
  assert_true(s.progress("different", None, [start]) is { "ignored": 1, .. })
  let receipt = s.receipt(
    @laborbit.Snapshot::new(
      device_id="d",
      room="A",
      seat="01",
      os="Windows",
      observed_at_ms=90UL,
      moon=Available("0.1.1"),
      workspace=Directory,
    ),
  )
  let rejected = try {
    ignore(s.progress("twice", None, [receipt.stringify()]))
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}

///|
test "a learner may change seats between checkpoints" {
  let src =
    #|[{"device_id":"a","room":"A","seat":"01","os":"Linux","software":[]},{"device_id":"b","room":"A","seat":"02","os":"Linux","software":[]}]
  let s = @laborbit.Inventory::new()
    .with_snapshot(src)
    .session(classroom().template, "A", "intro", "t", 1)
  let events = [
    s.event("x", "s1", "01", "start"),
    s.event("x", "s1", "02", "verified"),
    s.event("x", "s1", "02", "complete"),
  ]
  assert_true(
    s.progress("x", None, [Json::array(events).stringify()])
    is { "started": 1, "completed": 1, .. },
  )
}
