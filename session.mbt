///|
#derive(FromJson, ToJson)
pub struct Target {
  device_id : String
  seat : String
}

///|
pub extend Target with @json.FromJson::{from_json}

///|
pub extend Target with ToJson::{to_json}

///|
#derive(FromJson)
priv struct BatchInput {
  session_id : String
  task_id : String
  round : Int32
  room : String
  template : Json
  targets : Array[Target]
}

///|
/// Immutable seat assignments and requirements for one class round.
#derive(ToJson)
pub struct Session {
  session_id : String
  task_id : String
  round : Int32
  room : String
  template : CourseTemplate
  targets : ReadOnlyArray[Target]
}

///|
pub extend Session with ToJson::{to_json}

///|
fn batch(input : BatchInput) -> Session raise {
  validate_identifier("session_id", input.session_id)
  validate_identifier("task_id", input.task_id)
  validate_field(input.room, "room")
  guard input.round > 0 && !input.targets.is_empty() else {
    fail("expected positive round and nonempty roster")
  }
  let ids = Map([])
  let seats = Map([])
  for t in input.targets {
    validate_field(t.device_id, "device_id")
    validate_field(t.seat, "seat")
    guard !ids.contains(t.device_id) && !seats.contains(t.seat) else {
      fail("duplicate seat or device")
    }
    ids[t.device_id] = true
    seats[t.seat] = true
  }
  input.targets.sort_by_key(t => t.seat)
  {
    session_id: input.session_id,
    task_id: input.task_id,
    round: input.round,
    room: input.room,
    template: CourseTemplate::parse(input.template.stringify()),
    targets: ReadOnlyArray::from_array(input.targets[:]),
  }
}

///|
pub fn Session::parse(text : String) -> Session raise {
  batch(@json.from_json(@json.parse(text, reject_duplicate_keys=true)))
}

///|
pub fn Inventory::session(
  self : Inventory,
  course : CourseTemplate,
  room : String,
  session_id : String,
  task_id : String,
  round : Int32,
) -> Session raise {
  batch({
    session_id,
    task_id,
    round,
    room,
    template: course.to_json(),
    targets: self
    .devices(room~)
    .map(d => { device_id: d.device_id, seat: d.seat, }),
  })
}
