///|
test "same compiler error changes guidance with the installed version" {
  let text =
    #|{"checks":[{"key":"moon.version","expected":"0.1.1","actual":"0.1.1","status":"pass","reason":"matched"}],"starter_reason":"compile_error"}
  let matched = @laborbit.diagnose(text).stringify()
  let conflict = @laborbit.diagnose(
    text.replace(old="\"actual\":\"0.1.1\"", new="\"actual\":\"0.1.2\""),
  ).stringify()
  assert_true(matched.contains("文件和行号"))
  assert_true(conflict.contains("课程要求 0.1.1，本机为 0.1.2"))
  assert_false(conflict.contains("文件和行号"))
}

///|
test "inconclusive evidence requests facts without invented fixes" {
  let text =
    #|{"checks":[],"starter_reason":"compile_error","raw_log":"private"}
  let tip = @laborbit.diagnose(text).stringify()
  assert_true(tip.contains("缺少 moon 版本"))
  assert_false(tip.contains("private"))
  assert_false(tip.contains("moon install"))
  assert_true(
    @laborbit.diagnose(text, error_code="other")
    .stringify()
    .contains("证据不足"),
  )
}

///|
test "warnings stay visible and a passing report has no repair suggestions" {
  let s = classroom()
  let facts = @laborbit.Snapshot::new(
    device_id="d",
    room="A",
    seat="01",
    os="Windows",
    observed_at_ms=30UL,
    moon=Available("0.1.1"),
    workspace=Directory,
  )
  let source = s.starter_receipt(facts, "test", "passed").stringify()
  assert_true(@laborbit.diagnose(source) is { "guidance": [], .. })
  for
    code in [
      "dependency_conflict", "test_failed", "run_timeout", "resource_invalid", "moon_timeout",
      "workspace_missing",
    ] {
    let result = @laborbit.diagnose(source, error_code=code)
    assert_true(
      result
      is {
        "guidance": [{ "verify": String(v), "escalate": String(e), .. }],
        ..
      } &&
      !v.is_empty() &&
      !e.is_empty(),
    )
  }
  assert_true(s.receipt(facts) is { "status": "pass", .. })
}
