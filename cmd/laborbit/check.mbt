///|
fn read_snapshot(file : String) -> @lab.Snapshot raise @lab.InventoryError {
  let source = @fs.read_file_to_string(file) catch {
    _ => raise @lab.InvalidInventory("Cannot read snapshot: " + file)
  }
  @lab.Snapshot::parse(source) catch {
    @lab.InvalidInventory(reason) =>
      raise @lab.InvalidInventory(file + ": " + reason)
  }
}

///|
priv enum Source {
  Saved(String)
  Local(String, String, String, String)
}

///|
async fn check_course(path : String, source : Source) -> (Int32, String) {
  let template = read_template(path) catch {
    @lab.InvalidTemplate(reason) => return (1, reason)
  }
  let facts = try {
    match source {
      Saved(file) => read_snapshot(file)
      Local(device, room, seat, dir) => @probe.collect(device, room, seat, dir)
    }
  } catch {
    @lab.InvalidInventory(reason) => return (1, reason)
    _ => return (1, "Cannot collect local facts.")
  }
  (0, template.check(facts).to_json().stringify(indent=2))
}
