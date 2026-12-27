///|
/// A missing or null version represents an installed tool of unknown version.
#derive(ToJson, Eq)
pub struct Software {
  name : String
  version : String?
}

///|
pub impl @json.FromJson for Software with fn from_json(value, path) {
  guard value is Object(fields) else {
    raise @json.JsonDecodeError((path, "expected software object"))
  }
  guard fields.get("name") is Some(String(name)) else {
    raise @json.JsonDecodeError((path.add_key("name"), "expected tool name"))
  }
  let version = match fields.get("version") {
    None | Some(Null) => None
    Some(String(text)) => Some(text)
    _ =>
      raise @json.JsonDecodeError(
        (path.add_key("version"), "expected string or null"),
      )
  }
  { name, version, }
}

///|
pub extend Software with @json.FromJson::{from_json}

///|
pub extend Software with ToJson::{to_json}

///|
pub extend Software with Eq::{equal, not_equal}

///|
/// One workstation. Device IDs are global; seat labels are local to a room.
#derive(FromJson, ToJson, Eq)
pub struct Device {
  device_id : String
  room : String
  seat : String
  os : String
  software : Array[Software]
}

///|
pub extend Device with @json.FromJson::{from_json}

///|
pub extend Device with ToJson::{to_json}

///|
pub extend Device with Eq::{equal, not_equal}

///|
/// A validated inventory, indexed by device ID.
pub struct Inventory {
  priv by_id : Map[String, Device]
}

///|
/// Invalid JSON, a bad record, or a conflicting device/seat assignment.
pub(all) suberror InventoryError {
  InvalidInventory(String)
}

///|
/// Start with an empty inventory.
pub fn Inventory::new() -> Inventory {
  { by_id: Map([]), }
}

///|
fn validate_field(
  text : String,
  location : String,
) -> Unit raise InventoryError {
  if text.is_empty() || text.trim().length() != text.length() {
    raise InvalidInventory(
      location + ": expected non-empty text without outer whitespace",
    )
  }
}

///|
fn validate_device(device : Device, row : Int32) -> Unit raise InventoryError {
  let prefix = "record \{row}."
  validate_field(device.device_id, prefix + "device_id")
  validate_field(device.room, prefix + "room")
  validate_field(device.seat, prefix + "seat")
  validate_field(device.os, prefix + "os")
  let seen : Map[String, Int32] = Map([])
  for i, tool in device.software {
    let field = prefix + "software[\{i}]"
    validate_field(tool.name, field + ".name")
    if seen.get(tool.name) is Some(j) {
      raise InvalidInventory(field + ".name: duplicate of software[\{j}]")
    }
    seen[tool.name] = i
    if tool.version is Some(version) {
      validate_field(version, field + ".version")
    }
  }
}

///|
/// Merge one JSON array atomically. Each incoming device replaces its entire
/// previous record. Unmentioned devices stay in place. The input is unchanged
/// on both success and failure.
///
/// ```mbt check
/// test {
///   let source =
///     #|[{"device_id":"pc-01","room":"A","seat":"01","os":"Windows","software":[]}]
///   let stock = @laborbit.Inventory::new().with_snapshot(source)
///   assert_eq(stock.devices(room="A").length(), 1)
/// }
/// ```
pub fn Inventory::with_snapshot(
  self : Inventory,
  source : String,
) -> Inventory raise InventoryError {
  let json = @json.parse(source, reject_duplicate_keys=true) catch {
    e => raise InvalidInventory("invalid JSON: " + e.to_string())
  }
  guard json is Array(rows) else {
    raise InvalidInventory("expected a JSON array of device records")
  }
  let incoming : Map[String, Int32] = Map([])
  let next = self.by_id.copy()
  for i, value in rows {
    let row = i + 1
    let device : Device = @json.from_json(value) catch {
      e => raise InvalidInventory("record \{row}: " + e.to_string())
    }
    validate_device(device, row)
    if incoming.get(device.device_id) is Some(previous) {
      raise InvalidInventory(
        "record \{row}.device_id: \{device.device_id} duplicates record \{previous}",
      )
    }
    incoming[device.device_id] = row
    next[device.device_id] = device
  }
  // Check the final assignments so two devices may swap seats in one batch.
  let seats : Map[(String, String), String] = Map([])
  for id, device in next {
    let key = (device.room, device.seat)
    if seats.get(key) is Some(other) {
      let a = describe_device(other, incoming)
      let b = describe_device(id, incoming)
      raise InvalidInventory(
        "seat \{device.room}/\{device.seat} conflict: \{a} and \{b}",
      )
    }
    seats[key] = id
  }
  { by_id: next, }
}

///|
fn describe_device(id : String, incoming : Map[String, Int32]) -> String {
  match incoming.get(id) {
    Some(row) => "record \{row} (\{id})"
    None => "existing device \{id}"
  }
}

///|
/// Return detached records ordered by room and seat, optionally for one room.
pub fn Inventory::devices(self : Inventory, room? : String) -> Array[Device] {
  let result = []
  for device in self.by_id.values() {
    if room is Some(wanted) && wanted != device.room {
      continue
    }
    result.push({ ..device, software: device.software.copy(), })
  }
  result.sort_by_key(d => (d.room, d.seat))
  result
}
