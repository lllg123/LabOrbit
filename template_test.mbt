///|
fn invalid_template(text : String) -> String raise {
  ignore(@laborbit.CourseTemplate::parse(text)) catch {
    @laborbit.InvalidTemplate(reason) => return reason
  }
  fail("expected invalid template")
}

///|
test "template roundtrip keeps versions, order and recommendations" {
  let t = @laborbit.CourseTemplate::new(
    "lab", "1.0", "starter-1", "0.1.20261104",
  )
  let copy = @laborbit.CourseTemplate::parse(t.export_json())
  assert_eq(copy.export_json(), t.export_json())
  assert_true(copy.checks[0].required)
  assert_false(copy.checks[2].required)
}

///|
test "reject unknown schema, missing resource and ambiguous fields" {
  let source =
    #|{"schema_version":1,"course_id":"lab","template_version":"v1","resource_version":"r1","checks":[{"key":"workspace","expected":"directory","required":true}]}
  assert_true(
    invalid_template(source.replace(old=":1,", new=":2,")).contains(
      "schema_version",
    ),
  )
  assert_true(
    invalid_template(source.replace(old="\"resource_version\":\"r1\",", new="")).contains(
      "resource_version",
    ),
  )
  assert_true(
    invalid_template(source.replace(old="\"r1\"", new="\"\"")).contains(
      "resource_version",
    ),
  )
  assert_true(
    invalid_template(
      source.replace(old="\"r1\"", new="\"r1\",\"resource_version\":\"r2\""),
    ).contains("JSON"),
  )
  assert_true(
    invalid_template(source.replace(old="\"lab\"", new="\"../lab\"")).contains(
      "course_id",
    ),
  )
}

///|
test "check keys are unique even across severity levels" {
  let source =
    #|{"schema_version":1,"course_id":"lab","template_version":"1","resource_version":"r1","checks":[{"key":"workspace","expected":"directory","required":true},{"key":"workspace","expected":"directory","required":false}]}
  assert_true(invalid_template(source).contains("checks[1].key"))
}

///|
test "cannot publish a vacuous or unsupported set of checks" {
  let source =
    #|{"schema_version":1,"course_id":"lab","template_version":"1","resource_version":"r1","checks":[{"key":"workspace","expected":"directory","required":true}]}
  for
    item in [
      source.replace(old="true", new="false"),
      source.replace(old="workspace", new="script"),
      source.replace(old="directory", new="any"),
      source.replace(old="true", new="true,\"extra\":42"),
    ] {
    assert_true(invalid_template(item).contains("checks"))
  }
}
