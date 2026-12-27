///|
/// A check keeps the evidence and the next step together for offline review.
#derive(ToJson)
pub struct CheckResult {
  key : String
  required : Bool
  expected : String
  actual : String
  status : String
  reason : String
  next_step : String
}

///|
pub extend CheckResult with ToJson::{to_json}

///|
/// This report covers preflight only. Running a starter project is a later step.
#derive(ToJson)
pub struct PreflightReport {
  course_id : String
  template_version : String
  resource_version : String
  device_id : String
  room : String
  seat : String
  observed_at_ms : UInt64
  status : String
  warning_count : Int32
  checks : ReadOnlyArray[CheckResult]
}

///|
pub extend PreflightReport with ToJson::{to_json}

///|
priv enum Outcome {
  Match
  Mismatch(String, String)
  Unverified(String, String)
}

///|
fn evaluate(item : Requirement, facts : Snapshot) -> CheckResult {
  let (actual, outcome) : (String, Outcome) = match item.key {
    "moon.version" =>
      match facts.moon {
        Available(version) if version == item.expected => (version, Match)
        Available(version) =>
          (
            version,
            Mismatch(
              "moon_version_mismatch", "请管理员核对课程指定的 moon 版本，切换后重新自检。",
            ),
          )
        Missing =>
          (
            "missing",
            Mismatch(
              "moon_missing", "请确认已安装 MoonBit 且 moon 位于 PATH 中，再运行 moon version。",
            ),
          )
        TimedOut =>
          (
            "timeout",
            Unverified(
              "moon_timeout", "请重试 moon version，若仍超时请联系机房管理员。",
            ),
          )
        Unparseable =>
          (
            "unparseable",
            Unverified(
              "moon_unparseable", "请核对 moon version 首行的版本号，并向教师反馈输出格式。",
            ),
          )
        Failed =>
          (
            "failed",
            Unverified(
              "moon_execution_failed", "请在终端运行 moon version，检查执行权限和退出状态。",
            ),
          )
      }
    "workspace" =>
      match facts.workspace {
        Directory => ("directory", Match)
        Missing =>
          (
            "missing",
            Mismatch(
              "workspace_missing", "请检查课程目录是否已领取，选择正确的目录后复检。",
            ),
          )
        NotDirectory =>
          (
            "not_directory",
            Mismatch(
              "workspace_not_directory", "请选择实验项目所在目录，避免选择单个文件。",
            ),
          )
        Unknown =>
          (
            "unknown",
            Unverified(
              "workspace_unknown", "请确认目录可访问，必要时联系管理员检查权限。",
            ),
          )
      }
    "os" if facts.os == item.expected => (facts.os, Match)
    "os" if facts.os is ("Windows" | "Linux" | "macOS") =>
      (
        facts.os,
        Mismatch(
          "os_mismatch", "请向教师确认本机系统是否适用于本次实验。",
        ),
      )
    "os" =>
      (facts.os, Unverified("os_unknown", "请重新采集系统类型。"))
    _ =>
      (
        "unknown",
        Unverified("unsupported_check", "请检查模板格式版本。"),
      )
  }
  let (status, reason, next_step) = match outcome {
    Match => ("pass", "matched", "无需处理。")
    Mismatch(code, advice) =>
      (if item.required { "fail" } else { "warning" }, code, advice)
    Unverified(code, advice) =>
      (if item.required { "unknown" } else { "warning" }, code, advice)
  }
  {
    key: item.key,
    required: item.required,
    expected: item.expected,
    actual,
    status,
    reason,
    next_step,
  }
}

///|
/// Compare in template order. A confirmed mismatch takes priority over missing
/// evidence, and recommendations do not change the overall result.
///
/// ```mbt check
/// test {
///   let course = @laborbit.CourseTemplate::new("lab", "1", "res", "0.1.1")
///   let facts = @laborbit.Snapshot::new(
///     device_id="pc",
///     room="A",
///     seat="01",
///     os="Linux",
///     observed_at_ms=10UL,
///     moon=TimedOut,
///     workspace=Directory,
///   )
///   let report = course.check(facts)
///   assert_eq(report.status, "unknown")
///   assert_eq(report.warning_count, 1)
/// }
/// ```
pub fn CourseTemplate::check(
  self : CourseTemplate,
  facts : Snapshot,
) -> PreflightReport {
  let checks = self.checks.map(item => evaluate(item, facts))
  let mut status = "pass"
  let mut warning_count = 0
  for item in checks {
    match item.status {
      "fail" => status = "fail"
      "unknown" if status != "fail" => status = "unknown"
      "warning" => warning_count += 1
      _ => ()
    }
  }
  {
    course_id: self.course_id,
    template_version: self.template_version,
    resource_version: self.resource_version,
    device_id: facts.device_id,
    room: facts.room,
    seat: facts.seat,
    observed_at_ms: facts.observed_at_ms,
    status,
    warning_count,
    checks,
  }
}
