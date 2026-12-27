///|
fn classroom() -> @laborbit.Session raise {
  let source =
    #|[{"device_id":"d","room":"A","seat":"01","os":"Windows","software":[]},{"device_id":"x","room":"B","seat":"02","os":"Windows","software":[]}]
  let t = @laborbit.CourseTemplate::new("intro", "1", "res", "0.1.1")
  let s = @laborbit.Inventory::new()
    .with_snapshot(source)
    .session(t, "A", "class", "t", 2)
  @laborbit.Session::parse(s.to_json().stringify())
}

///|
test "batch rejects stale, wrong room and damaged files without dropping valid observations" {
  let s = classroom()
  assert_eq(s.targets.length(), 1)
  let facts = @laborbit.Snapshot::new(
    device_id="d",
    room="A",
    seat="01",
    os="Windows",
    observed_at_ms=20UL,
    moon=Available("0.1.1"),
    workspace=Directory,
  )
  let good = s.receipt(facts).stringify()
  let old = good.replace(old="\"round\":2", new="\"round\":1")
  let wrong = good.replace(old="\"room\":\"A\"", new="\"room\":\"B\"")
  let result = s.aggregate(
    Map([("1", good), ("2", good), ("3", old), ("4", wrong), ("5", "{")]),
  )
  assert_true(
    result
    is {
      "reported": 1,
      "counts": { "pass": 1, .. },
      "ignored": ["3", "4"],
      "damaged": ["5"],
      ..
    },
  )
}

///|
test "newest wins independent of order and failure wins ties" {
  let s = classroom()
  let make = fn(m : @laborbit.MoonFact, stamp : UInt64) raise {
    s
    .receipt(
      @laborbit.Snapshot::new(
        device_id="d",
        room="A",
        seat="01",
        os="Windows",
        observed_at_ms=stamp,
        moon=m,
        workspace=Directory,
      ),
    )
    .stringify()
  }
  let a = make(Missing, 1UL)
  let b = make(Available("0.1.1"), 2UL)
  let first = s.aggregate(Map([("a", a), ("b", b)]))
  assert_true(first == s.aggregate(Map([("b", b), ("a", a)])))
  assert_true(first is { "counts": { "pass": 1, .. }, .. })
  assert_true(
    s.aggregate(Map([("a", a), ("b", make(TimedOut, 1UL))]))
    is { "counts": { "fail": 1, .. }, .. },
  )
  assert_true(s.aggregate(Map([])) is { "counts": { "unreported": 1, .. }, .. })
}
