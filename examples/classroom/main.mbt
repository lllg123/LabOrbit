///|
/// Drive the actual native CLI. Keep all mutable files inside a fresh run.
async fn cli(args : Array[String]) -> String {
  let base = "_build/native/debug/build/cmd/laborbit/laborbit"
  let bin = if @async.platform is Windows || !@fs.exists(base) {
    base + ".exe"
  } else {
    base
  }
  let (code, out, err) = @process.collect_output(bin, args[:])
  guard code == 0 else { fail(args[0] + ": " + err.text()) }
  out.text().trim().to_owned()
}

///|
async fn save(path : String, args : Array[String]) -> Json {
  let text = cli(args)
  let value = @json.parse(text)
  @fs.write_file(path, text, create_mode=CreateNew)
  value
}

///|
fn check_seats(result : Json, fourth : String) -> Unit raise {
  guard result
    is {
      "total": 6,
      "reported": 5,
      "seats": [
        { "seat": "A01", "status": "pass", .. },
        { "seat": "A02", "status": "pass", .. },
        {
          "seat": "A03",
          "status": "fail",
          "reasons": ["moon_version_mismatch"],
          ..
        },
        { "seat": "A04", "status": String(status), .. },
        { "seat": "A05", "status": "unknown", "reasons": ["moon_timeout"], .. },
        { "seat": "A06", "status": "unreported", .. },
      ],
      ..
    } &&
    status == fourth else {
    fail("unexpected seat results: " + result.stringify())
  }
}

///|
async fn main {
  guard @env.args() is [_, root] && !root.is_empty() else {
    fail(
      "Run moon build first, then moon run examples/classroom -- NEW_DIRECTORY",
    )
  }
  @fs.mkdir(root, recursive=true, allow_exist=false)
  let begin = @env.now()
  let template = "examples/moonbit-intro/template.json"
  let session = root + "/session.json"
  ignore(
    save(session, [
      "session", "intro", "first", "1", "A", "fixtures/room-a/base.json", template,
    ]),
  )
  let bundle = cli([
    "pack", template, "examples/moonbit-intro/resources", root, "moon.mod", "moon.pkg",
    "course.json", "start.mbt", "start_test.mbt",
  ])
  let task = cli(["publish", session, bundle, root])
  let mut assets = ""
  let receipts = []
  for n in ["1", "2", "3", "4", "5"] {
    let device = "pc-0" + n
    let dir = root + "/" + device
    let reply = save(dir + ".claim.json", ["claim", task, bundle, device, dir])
    guard reply is { "status": "received", "delivery_id": String(id), .. } else {
      fail("claim failed: " + device)
    }
    if n == "4" {
      assets = dir + "/" + id + "/resources"
      @fs.rename(assets + "/start.mbt", root + "/original.mbt", replace=false)
      @fs.write_file(
        assets + "/exercise.mbt",
        @fs.read_file("fixtures/six-seats/exercise.mbt.txt"),
        create_mode=CreateNew,
      )
    }
    let path = dir + ".check.json"
    let args = match n {
      "3" => ["receipt", session, "fixtures/six-seats/a03.json"]
      "5" => ["receipt", session, "examples/moonbit-intro/timeout.json"]
      _ => ["starter", task, bundle, device, dir, "--confirm"]
    }
    let result = save(path, args)
    if n == "4" {
      guard result is { "starter_reason": "resource_invalid", .. } else {
        fail("missing file not detected")
      }
    }
    receipts.push(path)
  }
  receipts.push("fixtures/receipts/a06.json")
  receipts.push(receipts[0])
  let initial = save(root + "/before.json", ["aggregate", session, ..receipts])
  check_seats(initial, "fail")
  guard initial is { "counts": { "pass": 2, "fail": 2, .. }, .. } else {
    fail("incorrect first totals")
  }
  let first = @env.now()
  let repair = ["repair", task, bundle, "pc-04", root + "/pc-04"]
  let preview = save(root + "/preview.json", repair)
  guard preview
    is {
      "status": "preview",
      "changes": [
        { "path": "resources/start.mbt", "action": "restore_missing", .. },
      ],
      ..
    } &&
    !@fs.exists(assets + "/start.mbt") else {
    fail("invalid preview")
  }
  let work = @fs.read_file("fixtures/six-seats/exercise.mbt.txt").binary()
  assert_true(@fs.read_file(assets + "/exercise.mbt").binary() == work)
  let repaired = save(root + "/repair.json", [..repair, "--confirm"])
  guard repaired is { "status": "repaired", "recheck": recheck, .. } &&
    recheck is { "starter_reason": "passed", .. } else {
    fail("A04 failed recheck")
  }
  assert_true(
    @fs.read_file(assets + "/start.mbt").binary() ==
    @fs.read_file(root + "/original.mbt").binary(),
  )
  assert_true(@fs.read_file(assets + "/exercise.mbt").binary() == work)
  let updated = root + "/recheck.json"
  @fs.write_file(updated, recheck.stringify(), create_mode=CreateNew)
  receipts.push(updated)
  receipts.push(receipts[3])
  receipts.push(receipts[3])
  // Compile the learner's file separately, without changing the teacher's copy.
  let exercise = root + "/exercise"
  @fs.mkdir(exercise)
  for file in ["moon.mod", "moon.pkg", "exercise.mbt"] {
    @fs.write_file(
      exercise + "/" + file,
      @fs.read_file(assets + "/" + file),
      create_mode=CreateNew,
    )
  }
  let (code, log) = @process.collect_output_merged(
    "moon",
    ["check"],
    cwd=exercise,
  )
  guard code != 0 &&
    log.text().contains("exercise.mbt") &&
    log.text().contains("String") else {
    fail("expected learner type error")
  }
  let hint = save(root + "/advice.json", ["explain", updated, "compile_error"])
  assert_true(@fs.read_file(assets + "/exercise.mbt").binary() == work)
  guard hint
    is {
      "mode": "offline",
      "guidance": [{ "code": "compile_error", .. }, ..],
      ..
    } else {
    fail("offline hint missing")
  }
  let outcome = save(root + "/after.json", ["aggregate", session, ..receipts])
  check_seats(outcome, "pass")
  guard outcome
    is {
      "counts": { "pass": 3, "fail": 1, "unknown": 1, "unreported": 1, .. },
      ..
    } else {
    fail("incorrect final totals")
  }
  let progress = root + "/progress.json"
  let students = save(progress, [
    "progress", session, "twice", "fixtures/progress/roster.json", "fixtures/progress/events.json",
  ])
  guard students
    is { "total": 5, "started": 3, "verified": 2, "completed": 2, .. } else {
    fail("incorrect learner counts")
  }
  for format in ["html", "csv"] {
    let report = cli(["report", format, session, progress, ..receipts])
    let expected = if format == "html" {
      ["3/6", "3/5", "2/5", "resource_invalid", "A04", "A06"]
    } else {
      [
        "\"resource_invalid\",\"\",\"A04\",\"0\",\"1\"", "\"设备就绪\",\"3\",\"6\"",
        "\"已完成\",\"2\",\"5\"",
      ]
    }
    for token in expected {
      guard report.contains(token) else {
        fail("missing report field: " + token)
      }
    }
    @fs.write_file(root + "/classroom." + format, report, create_mode=CreateNew)
  }
  let timing : Json = {
    "preflight_ms": (first - begin).to_string(),
    "total_ms": (@env.now() - begin).to_string(),
  }
  @fs.write_file(
    root + "/timing.json",
    timing.stringify(),
    create_mode=CreateNew,
  )
  println("PASS: 5/6 reported, 2/6 -> 3/6 ready, 3/5 started, 2/5 completed")
  println(timing.stringify())
}
