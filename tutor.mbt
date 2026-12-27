///|
/// Rebuild the model input from a closed set of codes and typed facts.
/// Never copy arbitrary report keys, source text, identifiers or log excerpts.
pub fn tutor_body(source : String, model : String) -> Json raise {
  let input : DiagnosticInput = @json.from_json(
    @json.parse(source, reject_duplicate_keys=true),
  )
  let codes = []
  let checks : Array[Json] = []
  let allowed = [
    "moon_missing", "moon_timeout", "moon_unparseable", "moon_execution_failed",
    "moon_version_mismatch", "workspace_missing", "workspace_unknown", "workspace_not_directory",
    "os_unknown", "os_mismatch", "resource_invalid", "resource_missing", "compile_error",
    "dependency_conflict", "run_timeout", "execution_failed", "test_failed", "missing_project",
    "no_tests",
  ]
  if input.starter_reason is Some(code) && allowed.contains(code) {
    codes.push(code)
  }
  for item in input.checks {
    if allowed.contains(item.reason) && !codes.contains(item.reason) {
      codes.push(item.reason)
    }
    if item.key == "moon.version" &&
      item.expected.length() <= 24 &&
      MoonFact::from_version(item.expected) is Available(_) {
      let actual = if item.actual.length() <= 24 &&
        MoonFact::from_version(item.actual) is Available(_) {
        item.actual
      } else {
        "unknown"
      }
      checks.push({
        "key": "moon.version",
        "expected": item.expected,
        "actual": actual,
      })
    } else if item.key == "workspace" && item.expected == "directory" {
      checks.push({ "key": "workspace", "expected": "directory" })
    } else if item.key == "os" &&
      item.expected is ("Linux" | "Windows" | "macOS") {
      checks.push({ "key": "os", "expected": item.expected })
    }
  }
  let facts : Json = {
    "requirements": checks,
    "error_codes": @json.to_json(codes),
  }
  {
    "model": model,
    "messages": [
      {
        "role": "system",
        "content": "你是 MoonBit 实验助教。仅用中文简短说明可能原因、验证步骤和向教师求助条件。只依据给定证据，不提供脚本或修改系统的指令。",
      },
      { "role": "user", "content": facts.stringify() },
    ],
    "stream": false,
    "max_tokens": 512,
  }
}
