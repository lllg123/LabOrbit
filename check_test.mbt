///|
fn sample(
  moon : @laborbit.MoonFact,
  workspace : @laborbit.WorkspaceFact,
  os~ : String = "Windows",
) -> @laborbit.Snapshot raise {
  @laborbit.Snapshot::new(
    device_id="pc",
    room="A",
    seat="A01",
    os~,
    observed_at_ms=123UL,
    moon~,
    workspace~,
  )
}

///|
fn lesson() -> @laborbit.CourseTemplate raise {
  @laborbit.CourseTemplate::new("intro", "v1", "exercise-1", "0.1.1")
}

///|
test "stable report order and timestamp survive a snapshot roundtrip" {
  let course = lesson()
  let facts = sample(Available("0.1.1"), Directory)
  let report = course.check(facts)
  let replay = course.check(@laborbit.Snapshot::parse(facts.export_json()))
  assert_eq(report.to_json().stringify(), replay.to_json().stringify())
  assert_eq(report.status, "pass")
  assert_eq(report.warning_count, 0)
  assert_eq(report.checks[0].key, "moon.version")
  assert_eq(report.checks[1].key, "workspace")
  assert_eq(report.checks[2].key, "os")
  assert_eq(report.observed_at_ms, 123UL)
  assert_eq(report.resource_version, "exercise-1")
}

///|
test "wrong version reports expected, observed and a concrete next step" {
  let report = lesson().check(sample(Available("0.1.2"), Directory))
  assert_eq(report.status, "fail")
  let item = report.checks[0]
  assert_eq(item.reason, "moon_version_mismatch")
  assert_eq(item.expected, "0.1.1")
  assert_eq(item.actual, "0.1.2")
  assert_true(item.next_step.contains("版本"))
}

///|
test "missing is confirmed, timeout, parse failure and launch failure are not" {
  let course = lesson()
  let missing = course.check(sample(Missing, Directory))
  assert_eq(missing.status, "fail")
  assert_eq(missing.checks[0].reason, "moon_missing")
  let cases : Array[(@laborbit.MoonFact, String)] = [
    (TimedOut, "moon_timeout"),
    (Unparseable, "moon_unparseable"),
    (Failed, "moon_execution_failed"),
  ]
  for pair in cases {
    let (fact, code) = pair
    let report = course.check(sample(fact, Directory))
    assert_eq(report.status, "unknown")
    assert_eq(report.checks[0].reason, code)
  }
}

///|
test "workspace failures override inconclusive evidence in either order" {
  let course = lesson()
  let report = course.check(sample(TimedOut, Missing))
  assert_eq(report.status, "fail")
  assert_eq(report.checks[1].reason, "workspace_missing")
  assert_eq(course.check(sample(Missing, Unknown)).status, "fail")
  assert_eq(course.check(sample(Available("0.1.1"), Unknown)).status, "unknown")
  assert_eq(
    course.check(sample(Available("0.1.1"), NotDirectory)).checks[1].reason,
    "workspace_not_directory",
  )
}

///|
test "OS recommendation does not block a non-Windows machine" {
  let report = lesson().check(sample(Available("0.1.1"), Directory, os="Linux"))
  assert_eq(report.status, "pass")
  assert_eq(report.warning_count, 1)
  assert_eq(report.checks[2].status, "warning")
  assert_eq(report.checks[2].reason, "os_mismatch")
}

///|
test "custom template order and severity control the report" {
  let text =
    #|{"schema_version":1,"course_id":"intro","template_version":"2","resource_version":"ex2","checks":[{"key":"os","expected":"Linux","required":true},{"key":"moon.version","expected":"0.1.1","required":false}]}
  let course = @laborbit.CourseTemplate::parse(text)
  let report = course.check(sample(TimedOut, Missing, os="Linux"))
  assert_eq(report.status, "pass")
  assert_eq(report.checks.length(), 2)
  assert_eq(report.checks[0].key, "os")
  assert_eq(report.checks[1].status, "warning")
  assert_eq(report.warning_count, 1)
  assert_eq(course.check(sample(TimedOut, Directory)).status, "fail")
}

///|
test "an invalid version cannot become a match through an edited file" {
  let template = lesson().export_json().replace(old="0.1.1", new="invalid")
  let snapshot = sample(Available("0.1.1"), Directory)
    .export_json()
    .replace(old="0.1.1", new="invalid")
  let invalid_course = try {
    ignore(@laborbit.CourseTemplate::parse(template))
    false
  } catch {
    @laborbit.InvalidTemplate(_) => true
  }
  let invalid_snapshot = try {
    ignore(@laborbit.Snapshot::parse(snapshot))
    false
  } catch {
    @laborbit.InvalidInventory(_) => true
  }
  assert_true(invalid_course && invalid_snapshot)
}
