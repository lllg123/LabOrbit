///|
/// Only an actual version observation counts as a successful probe.
pub(all) enum MoonFact {
  Available(String)
  Missing
  TimedOut
  Unparseable
  Failed
}

///|
pub(all) enum WorkspaceFact {
  Directory
  Missing
  NotDirectory
  Unknown
}

///|
/// One device observation, with no local path or raw process output.
pub struct Snapshot {
  device_id : String
  room : String
  seat : String
  os : String
  observed_at_ms : UInt64
  moon : MoonFact
  workspace : WorkspaceFact
}

///|
/// Parse the same three-part numeric version in templates, live and saved facts.
pub fn MoonFact::from_version(version : StringView) -> MoonFact {
  let parts = version.split(".").to_array()
  guard parts.length() == 3 &&
    parts.all(s => !s.is_empty() && s.iter().all(c => c.is_ascii_digit())) else {
    return Unparseable
  }
  Available(version.to_owned())
}

///|
pub fn MoonFact::status(self : MoonFact) -> String {
  match self {
    Available(_) => "ok"
    Missing => "missing"
    TimedOut => "timeout"
    Unparseable => "unparseable"
    Failed => "failed"
  }
}

///|
pub fn WorkspaceFact::status(self : WorkspaceFact) -> String {
  match self {
    Directory => "directory"
    Missing => "missing"
    NotDirectory => "not_directory"
    Unknown => "unknown"
  }
}

///|
/// Use the same identity rules as the inventory.
pub fn Snapshot::new(
  device_id~ : String,
  room~ : String,
  seat~ : String,
  os~ : String,
  observed_at_ms~ : UInt64,
  moon~ : MoonFact,
  workspace~ : WorkspaceFact,
) -> Snapshot raise InventoryError {
  validate_field(device_id, "device_id")
  validate_field(room, "room")
  validate_field(seat, "seat")
  validate_field(os, "os")
  guard observed_at_ms > 0UL else {
    raise InvalidInventory("observed_at_ms: expected a positive timestamp")
  }
  if moon is Available(version) {
    guard MoonFact::from_version(version) is Available(_) else {
      raise InvalidInventory(
        "moon.version: expected a three-part numeric version",
      )
    }
  }
  { device_id, room, seat, os, observed_at_ms, moon, workspace, }
}

///|
/// Export a one-record inventory with the extra observations needed for replay.
pub fn Snapshot::export_json(self : Snapshot) -> String {
  let software : Array[Software] = match self.moon {
    Available(version) => [{ name: "moon", version: Some(version), }]
    _ => []
  }
  let row : Json = {
    "device_id": self.device_id,
    "room": self.room,
    "seat": self.seat,
    "os": self.os,
    "software": @json.to_json(software),
    "observed_at_ms": self.observed_at_ms.to_string(),
    "moon_status": self.moon.status(),
    "workspace_status": self.workspace.status(),
  }
  Json::array([row]).stringify(indent=2)
}

///|
#derive(FromJson)
priv struct Evidence {
  observed_at_ms : UInt64
  moon_status : String
  workspace_status : String
}

///|
/// Read a single raw probe file. A plain inventory is not proof of a check.
pub fn Snapshot::parse(source : String) -> Snapshot raise InventoryError {
  let json = @json.parse(source, reject_duplicate_keys=true) catch {
    e => raise InvalidInventory("invalid JSON: " + e.to_string())
  }
  guard json is Array([row]) else {
    raise InvalidInventory("expected exactly one device snapshot")
  }
  let device : Device = @json.from_json(row) catch {
    e => raise InvalidInventory(e.to_string())
  }
  validate_device(device, 1)
  let facts : Evidence = @json.from_json(row) catch {
    e => raise InvalidInventory(e.to_string())
  }
  let tools = device.software.filter(tool => tool.name == "moon")
  let moon : MoonFact = match (facts.moon_status, tools) {
    ("ok", [{ version: Some(version), .. }]) => Available(version)
    ("missing", []) => Missing
    ("timeout", []) => TimedOut
    ("unparseable", []) => Unparseable
    ("failed", []) => Failed
    _ =>
      raise InvalidInventory(
        "moon_status: unsupported or inconsistent with software",
      )
  }
  let workspace : WorkspaceFact = match facts.workspace_status {
    "directory" => Directory
    "missing" => Missing
    "not_directory" => NotDirectory
    "unknown" => Unknown
    _ => raise InvalidInventory("workspace_status: unsupported observation")
  }
  Snapshot::new(
    device_id=device.device_id,
    room=device.room,
    seat=device.seat,
    os=device.os,
    observed_at_ms=facts.observed_at_ms,
    moon~,
    workspace~,
  )
}
