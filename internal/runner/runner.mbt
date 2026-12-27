///|
pub struct Context {
  task : @lab.Delivery
  archive : @lab.Bundle
  target : @lab.Target
  dir : String
}

///|
pub async fn open(
  task_path : String,
  file : String,
  device : String,
  root : String,
) -> Context {
  let task = @lab.Delivery::parse(@fs.read_file(task_path).text())
  guard task.session.targets.iter().filter(t => t.device_id == device).next()
    is Some(target) else {
    fail("device is outside this roster")
  }
  let archive = @bundle.load(file)
  guard task.session.pin(archive).id() == task.id() else {
    fail("bundle does not match task")
  }
  guard @fs.kind(root, follow_symlink=false) == Directory else {
    fail("invalid workspace")
  }
  let history : Array[String] = @json.from_json(
    @json.parse(@fs.read_file(root + "/current.json").text()),
  )
  guard !history.is_empty() && history[history.length() - 1] == task.id() else {
    fail("inactive task")
  }
  let dir = root + "/" + task.id()
  guard @fs.kind(dir, follow_symlink=false) == Directory else {
    fail("invalid installation")
  }
  { task, archive, target, dir, }
}

///|
fn classify(step : String, code : Int32, output : String) -> String {
  if code == 0 {
    if step == "test" && output.contains("Total tests: 0,") {
      return "no_tests"
    }
    return "passed"
  }
  let log = output.to_lower()
  if [
      "dependency", "dependencies", "version conflict", "failed to resolve", "no matching version",
      "module not found",
    ].any(s => log.contains(s)) {
    return "dependency_conflict"
  }
  if step == "check" || log.contains("error: [") {
    "compile_error"
  } else {
    "test_failed"
  }
}

///|
async fn execute(
  timeout : Int32,
  invoke : async (String) -> (Int32, String),
) -> (String, String) {
  for step in ["check", "test"] {
    let result = @async.with_timeout_opt(timeout, () => invoke(step)) catch {
      _ => return (step, "execution_failed")
    }
    guard result is Some((code, output)) else { return (step, "run_timeout") }
    let reason = classify(step, code, output)
    if reason != "passed" {
      return (step, reason)
    }
  }
  ("test", "passed")
}

///|
async fn isolated(archive : @lab.Bundle) -> (String, String) {
  guard archive.paths().contains("moon.mod") else {
    return ("prepare", "missing_project")
  }
  let dir = @fs.tmpdir(prefix="laborbit-starter")
  defer @fs.rmdir(dir, recursive=true)
  @workspace.stage(archive, dir + "/copy")
  execute(60000, step => {
    let (code, log) = @process.collect_output_merged(
      "moon",
      [step],
      cwd=dir + "/copy/resources",
    )
    (code, log.text())
  })
}

///|
/// Produce a C07 receipt including the check evidence, without the raw compiler log.
pub async fn Context::run(self : Context) -> Json {
  let session = self.task.session
  let facts = @probe.collect(
    self.target.device_id,
    session.room,
    self.target.seat,
    self.dir + "/resources",
  )
  let report = session.template.check(facts)
  let (step, reason) = if report.status != "pass" {
    ("environment", "blocked")
  } else {
    try {
      @workspace.verify(self.archive, self.dir)
      isolated(self.archive) catch {
        _ => ("prepare", "execution_failed")
      }
    } catch {
      _ => ("prepare", "resource_invalid")
    }
  }
  session.starter_receipt(facts, step, reason)
}
