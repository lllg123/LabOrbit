///|
test "a mixed lab keeps OS advice separate from missing and uncertain toolchains" {
  let inventory =
    #|[{"device_id":"a","seat":"01","room":"A","os":"Linux","software":[]},{"device_id":"b","seat":"02","room":"A","os":"Windows","software":[]},{"device_id":"c","seat":"03","room":"A","os":"Linux","software":[]}]
  let t = @laborbit.CourseTemplate::new("intro", "1", "res", "0.1.1")
  let s = @laborbit.Inventory::new()
    .with_snapshot(inventory)
    .session(t, "A", "class", "lab", 1)
  let receipt = fn(id, seat, os, moon : @laborbit.MoonFact, time) raise {
    s
    .receipt(
      @laborbit.Snapshot::new(
        device_id=id,
        seat~,
        room="A",
        os~,
        moon~,
        workspace=Directory,
        observed_at_ms=time,
      ),
    )
    .stringify()
  }
  let files = Map([
    ("linux", receipt("a", "01", "Linux", Available("0.1.1"), 1UL)),
    ("win", receipt("b", "02", "Windows", Missing, 1UL)),
    ("timeout", receipt("c", "03", "Linux", TimedOut, 1UL)),
  ])
  assert_true(
    s.aggregate(files)
    is { "counts": { "pass": 1, "fail": 1, "unknown": 1, .. }, .. },
  )
  let progress = s.progress("intro", None, []).stringify()
  let before = s.report(progress, files)
  assert_true(before.seats.map(x => x.status) == ["pass", "fail", "unknown"])
  files["retry"] = receipt("b", "02", "Windows", Available("0.1.1"), 2UL)
  let after = s.report(progress, files)
  assert_true(after.seats.map(x => x.status) == ["pass", "pass", "unknown"])
  assert_true(
    s.aggregate(files)
    is {
      "reported": 3,
      "counts": { "pass": 2, "fail": 0, "unknown": 1, .. },
      ..
    },
  )
}
