///|
test "latest result clears current issue but preserves class history once per device" {
  let s = classroom()
  let progress = s.progress("x", None, []).stringify()
  let receipt = fn(moon : @laborbit.MoonFact, stamp : UInt64) raise {
    s
    .receipt(
      @laborbit.Snapshot::new(
        device_id="d",
        seat="01",
        room="A",
        os="Windows",
        moon~,
        workspace=Directory,
        observed_at_ms=stamp,
      ),
    )
    .stringify()
  }
  let bad = receipt(Missing, 5UL)
  let previous = bad.replace(old="\"round\":2", new="\"round\":1")
  let files = Map([
    ("a", bad),
    ("b", bad),
    ("c", bad),
    ("d", previous),
    ("broken", "{"),
  ])
  let r = s.report(progress, files)
  assert_eq(r.damaged, 1)
  assert_eq(r.issues.length(), 1)
  assert_eq(r.issues[0].current.length(), 1)
  assert_eq(r.issues[0].cumulative.length(), 1)
  files["success"] = receipt(Available("0.1.1"), 10UL)
  let after = s.report(progress, files)
  assert_eq(after.seats[0].status, "pass")
  assert_true(after.issues[0].current.is_empty())
  assert_eq(after.issues[0].cumulative[0], "01")
  let history = s.report(progress, Map([("old", previous)]))
  assert_eq(history.issues.length(), 1)
  assert_eq(history.seats[0].status, "unreported")
  let other = s.report(
    progress,
    Map([("other", bad.replace(old="class", new="other"))]),
  )
  assert_true(other.issues.is_empty())
}

///|
test "mismatched reports are rejected and no roster stays distinct from empty" {
  let s = classroom()
  let progress = s.progress("x", None, []).stringify()
  assert_true(s.report(progress, Map([])).total is None)
  assert_true(
    s.report(s.progress("x", Some("[]"), []).stringify(), Map([])).total
    is Some(0),
  )
  let rejected = try {
    ignore(s.report(progress.replace(old="class", new="other"), Map([])))
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}
