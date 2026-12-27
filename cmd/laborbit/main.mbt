///|
const HELP : String =
  #|LabOrbit - MoonBit classroom tools
  #|
  #|Usage: laborbit [--help]
  #|       laborbit inventory [--room ROOM] FILE [FILE ...]
  #|       laborbit template new COURSE VERSION RESOURCE_VERSION MOON_VERSION
  #|       laborbit template validate FILE
  #|       laborbit template publish FILE DIR
  #|       laborbit probe DEVICE ROOM SEAT DIR
  #|       laborbit pack TEMPLATE SOURCE STORE PATH [PATH ...]
  #|       laborbit verify BUNDLE [DIRECTORY]
  #|       laborbit publish SESSION_FILE BUNDLE STORE
  #|       laborbit claim TASK_FILE BUNDLE DEVICE WORKSPACE
  #|       laborbit starter TASK_FILE BUNDLE DEVICE WORKSPACE --confirm
  #|       laborbit repair TASK_FILE BUNDLE DEVICE WORKSPACE [--confirm]
  #|       laborbit explain REPORT [EXERCISE_ERROR_CODE]
  #|       laborbit tutor REPORT [--confirm PREVIEW_DIGEST]
  #|       laborbit event SESSION EXERCISE STUDENT SEAT start|verified|complete
  #|       laborbit progress SESSION EXERCISE ROSTER_OR_DASH [EVENT ...]
  #|       laborbit report html|csv SESSION PROGRESS [RECEIPT ...]
  #|       laborbit deliveries TASK_FILE [REPLY ...]
  #|       laborbit session SESSION TASK ROUND ROOM INVENTORY TEMPLATE
  #|       laborbit receipt SESSION_FILE SNAPSHOT
  #|       laborbit aggregate SESSION_FILE [RECEIPT ...]
  #|       laborbit aggregate-snapshots SESSION_FILE [SNAPSHOT ...]
  #|       laborbit check TEMPLATE SNAPSHOT
  #|       laborbit self-check TEMPLATE DEVICE ROOM SEAT DIR
  #|  check         Compare a saved probe with the course template
  #|  self-check    Probe this machine and report pass, fail or unknown
  #|  inventory     Merge UTF-8 JSON snapshots in order and print JSON
  #|  --room ROOM   Select one room after merging
  #|  -h, --help    Show this help

///|
fn inventory(files : ArrayView[String], room : String?) -> (Int32, String) {
  if files.is_empty() || files.any(f => f.has_prefix("-")) {
    return (2, "Expected inventory JSON file(s). Run laborbit --help.")
  }
  let mut stock = @lab.Inventory::new()
  for file in files {
    let source = @fs.read_file_to_string(file) catch {
      _ => return (1, "Cannot read UTF-8 inventory file: " + file)
    }
    stock = stock.with_snapshot(source) catch {
      @lab.InvalidInventory(reason) => return (1, file + ": " + reason)
    }
  }
  (0, @json.to_json(stock.devices(room?)).stringify(indent=2))
}

///|
async fn run(args : ArrayView[String]) -> (Int32, String) {
  match args {
    [] | ["--help"] | ["-h"] => (0, HELP)
    ["report", format, file, progress, .. paths] if format is ("html" | "csv") =>
      try {
        let receipts = Map([])
        for path in paths {
          receipts[path] = @fs.read_file_to_string(path) catch { _ => "" }
        }
        let r = session_file(file).report(
          @fs.read_file_to_string(progress),
          receipts,
        )
        (0, if format == "html" { @report.html(r) } else { @report.csv(r) })
      } catch {
        e => (1, e.to_string())
      }
    ["event", ..] | ["progress", ..] =>
      progress_command(args) catch {
        e => (1, e.to_string())
      }
    ["tutor", file] | ["tutor", file, "--confirm", _] =>
      try {
        let answer = @provider.tutor(
          @fs.read_file_to_string(file),
          @env.get_env_var("LABORBIT_AI_URL").unwrap_or(""),
          @env.get_env_var("LABORBIT_AI_MODEL").unwrap_or(""),
          @env.get_env_var("LABORBIT_AI_KEY").unwrap_or(""),
          if args.length() == 4 {
            Some(args[3])
          } else {
            None
          },
        )
        (0, answer.stringify(indent=2))
      } catch {
        _ => (1, "Expected a structured diagnostic report.")
      }
    ["explain", file] | ["explain", file, _] =>
      try {
        let error_code = if args.length() == 3 { Some(args[2]) } else { None }
        (
          0,
          @lab.diagnose(@fs.read_file_to_string(file), error_code?).stringify(
            indent=2,
          ),
        )
      } catch {
        _ => (1, "Expected a readable preflight or starter report with checks.")
      }
    ["repair", task, file, device, root]
    | ["repair", task, file, device, root, "--confirm"] =>
      try {
        let context = @runner.open(task, file, device, root)
        if args.length() == 6 {
          let facts = @probe.collect(
            device,
            context.task.session.room,
            context.target.seat,
            context.dir,
          )
          let report = context.archive.template.check(facts)
          if report.status != "pass" || facts.moon.status() != "ok" {
            let blocked : Json = {
              "status": "blocked",
              "reason": "contact_administrator",
              "preflight": report.to_json(),
            }
            return (0, blocked.stringify(indent=2))
          }
        }
        let result = @workspace.repair(
          context.archive,
          context.dir,
          args.length() == 6,
          () => context.run(),
        )
        (0, result.stringify(indent=2))
      } catch {
        e => (1, e.to_string())
      }
    ["starter", task, file, device, root, "--confirm"] =>
      try {
        let context = @runner.open(task, file, device, root)
        (0, context.run().stringify(indent=2))
      } catch {
        e => (1, e.to_string())
      }
    ["publish", ..] | ["claim", ..] | ["deliveries", ..] =>
      delivery_command(args) catch {
        e => (1, "Delivery error: " + e.to_string())
      }
    ["pack", template, source, store, .. paths] if !paths.is_empty() =>
      (0, @bundle.pack(read_template(template), source, store, paths)) catch {
        e => (1, e.to_string())
      }
    ["verify", file] | ["verify", file, _] =>
      try {
        let archive = @bundle.load(file)
        if args.length() == 3 {
          @bundle.verify_dir(archive, args[2])
        }
        (0, archive.manifest.stringify(indent=2))
      } catch {
        e => (1, e.to_string())
      }
    ["session", ..]
    | ["receipt", ..]
    | ["aggregate", ..]
    | ["aggregate-snapshots", ..] =>
      batch_command(args) catch {
        e => (1, "Batch error: " + e.to_string())
      }
    ["check", path, file] => check_course(path, Saved(file))
    ["self-check", path, device, room, seat, dir] =>
      check_course(path, Local(device, room, seat, dir))
    ["probe", device, room, seat, dir] => {
      let snapshot = @probe.collect(device, room, seat, dir) catch {
        @lab.InvalidInventory(reason) => return (1, reason)
        _ => return (1, "Cannot collect local facts.")
      }
      (0, snapshot.export_json())
    }
    ["template", "new", course, version, resource, moon] => {
      let template = @lab.CourseTemplate::new(course, version, resource, moon) catch {
        @lab.InvalidTemplate(reason) => return (1, reason)
      }
      (0, template.export_json())
    }
    ["template", "validate", file] => {
      let template = read_template(file) catch {
        @lab.InvalidTemplate(reason) => return (1, reason)
      }
      (0, template.export_json())
    }
    ["template", "publish", file, dir] => publish_template(file, dir)
    ["inventory", "--room", room, .. files] => {
      if room.trim().is_empty() || room.has_prefix("-") {
        return (2, "Expected a room after --room.")
      }
      inventory(files, Some(room))
    }
    ["inventory", .. files] => inventory(files, None)
    _ => (2, "Invalid arguments. Run laborbit --help.")
  }
}

///|
async fn main {
  let (code, message) = run(@env.args()[1:])
  if code != 0 {
    eprintln(message)
    @env.exit(code)
  }
  println(message)
}
