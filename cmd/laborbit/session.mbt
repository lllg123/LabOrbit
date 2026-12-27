///|
fn session_file(path : String) -> @lab.Session raise {
  @lab.Session::parse(@fs.read_file_to_string(path))
}

///|
fn batch_command(args : ArrayView[String]) -> (Int32, String) raise {
  let value = match args {
    ["session", sid, tid, round, room, inventory_file, template] => {
      let stock = @lab.Inventory::new().with_snapshot(
        @fs.read_file_to_string(inventory_file),
      )
      stock
      .session(
        read_template(template),
        room,
        sid,
        tid,
        @json.from_json(@json.parse(round)),
      )
      .to_json()
    }
    ["receipt", task, file] => session_file(task).receipt(read_snapshot(file))
    ["aggregate", task, .. files] | ["aggregate-snapshots", task, .. files] => {
      let s = session_file(task)
      let inputs = Map([])
      for path in files {
        inputs[path] = try {
          if args[0] == "aggregate-snapshots" {
            s.receipt(read_snapshot(path)).stringify()
          } else {
            @fs.read_file_to_string(path)
          }
        } catch {
          _ => ""
        }
      }
      s.aggregate(inputs)
    }
    _ => return (2, "Invalid batch arguments. Run laborbit --help.")
  }
  (0, value.stringify(indent=2))
}
