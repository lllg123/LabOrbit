///|
#derive(FromJson)
priv struct EvidenceItem {
  key : String
  expected : String
  actual : String
  status : String
  reason : String
}

///|
#derive(FromJson)
priv struct DiagnosticInput {
  checks : Array[EvidenceItem]
  starter_reason : String?
}

///|
fn advice(code : String, version : EvidenceItem?) -> (String, String, String) {
  match code {
    "compile_error" => {
      guard version is Some(v) else {
        return (
          "缺少 moon 版本检查项，暂时无法判断编译失败与工具链的关系。",
          "请提供课程要求的版本和本机版本检查结果。", "若模板没有版本要求，请教师补充。",
        )
      }
      guard MoonFact::from_version(v.expected) is Available(_) &&
        MoonFact::from_version(v.actual) is Available(_) else {
        return (
          "尚未取得可比较的工具链版本，编译失败的原因未确定。",
          "请重新自检，补充期望版本和实测版本。", "若仍无法采集，请联系机房管理员。",
        )
      }
      if v.expected != v.actual {
        return (
          "编译失败时版本不一致，课程要求 \{v.expected}，本机为 \{v.actual}，可能存在语法或接口差异。",
          "请先让管理员核对工具链，版本一致后复测同一示例。",
          "若版本一致后仍失败，请把首条编译错误的位置和错误码交给教师。",
        )
      }
      (
        "编译失败时工具链版本与课程要求一致。", "从首条错误指向的文件和行号开始，核对类型、名称和导入，再检查相同项目。",
        "未改动的教师示例也失败时，请将错误码和位置发给教师。",
      )
    }
    "moon_version_mismatch" =>
      (
        "工具链版本与课程要求不同。", "核对本机 moon version 输出和模板要求。",
        "请管理员切换课程指定版本后复检。",
      )
    "moon_missing" =>
      (
        "本机未找到 moon。", "检查 MoonBit 是否已安装，终端能否找到 moon。",
        "请管理员核对安装位置和 PATH。",
      )
    "moon_timeout" | "moon_unparseable" | "moon_execution_failed" =>
      (
        "版本采集超时、失败或输出无法识别，缺少有效版本证据。",
        "重新采集并核对 moon version 的首行输出。", "若仍无有效版本，请管理员检查工具链和权限。",
      )
    "dependency_conflict" =>
      (
        "项目依赖未能解析，可能存在版本冲突或缺少依赖。",
        "核对 moon.mod 中的依赖版本与教师原始示例，确认依赖能否取得。",
        "若课程包原样也失败，请教师核对发布的依赖版本。",
      )
    "workspace_missing" | "workspace_not_directory" | "workspace_unknown" =>
      (
        "课程目录不存在、选错或无法访问。", "核对领取记录和目录位置，确认选中的是目录。",
        "若目录仍不可访问，请管理员检查权限。",
      )
    "os_mismatch" | "os_unknown" =>
      (
        "系统类型不匹配或未识别。", "核对课程平台要求，并区分建议项和必需项。",
        "平台兼容性不明确时请教师确认。",
      )
    "resource_invalid" | "resource_missing" =>
      (
        "受管文件缺失、已改变或无法读取。", "先预览资源差异，确认个人练习已另存。",
        "若资源包版本不符或存在权限问题，请教师重新核对任务。",
      )
    "run_timeout" =>
      (
        "示例未在时限内完成，暂时不能判断是否通过。", "检查设备负载和依赖获取情况，记录超时阶段后重试。",
        "重复超时时请教师复核示例的运行条件。",
      )
    "test_failed" =>
      (
        "示例测试未通过。", "对照首个失败用例的输入、预期值与实际值。",
        "原始示例也未通过时，请教师检查测试用例。",
      )
    "missing_project" | "no_tests" =>
      (
        "示例缺少项目配置或没有可运行的测试。", "核对资源清单中的 moon.mod 与测试文件。",
        "请教师补齐项目文件并发布新版本。",
      )
    "execution_failed" =>
      (
        "未能完成检查，缺少有效运行结果。", "核对工具链、目录权限及剩余磁盘空间。",
        "再次失败时请管理员排查运行环境。",
      )
    _ =>
      (
        "现有证据不足，缺少可识别的错误类别。", "请补充检查项、失败阶段及首条错误码。",
        "无法取得这些信息时，请教师协助复现。",
      )
  }
}

///|
/// Explain only structured evidence. An optional exercise error does not
/// modify the classroom result or trigger any recovery action.
pub fn diagnose(source : String, error_code? : String) -> Json raise {
  let json = @json.parse(source, reject_duplicate_keys=true)
  let input : DiagnosticInput = @json.from_json(json)
  let version = input.checks.iter().filter(c => c.key == "moon.version").next()
  let codes : Array[String] = []
  if error_code is Some(code) {
    codes.push(code)
  } else if input.starter_reason is Some(reason) &&
    reason != "passed" &&
    reason != "blocked" {
    codes.push(reason)
  }
  for item in input.checks {
    if item.status != "pass" && !codes.contains(item.reason) {
      codes.push(item.reason)
    }
  }
  if codes.is_empty() &&
    (
      input.checks.is_empty() ||
      input.starter_reason == Some("blocked") ||
      json is { "status": "fail" | "unknown", .. }
    ) {
    codes.push("insufficient_evidence")
  }
  let tips : Array[Json] = []
  for code in codes {
    let (cause, verify, escalate) = advice(code, version)
    tips.push({
      "code": code,
      "cause": cause,
      "verify": verify,
      "escalate": escalate,
    })
  }
  { "mode": "offline", "guidance": tips }
}
