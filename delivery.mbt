///|
#derive(FromJson)
priv struct TaskInput {
  session : Json
  bundle_digest : String
}

///|
/// A task pins both the roster and the exact bundle.
#derive(ToJson)
pub struct Delivery {
  session : Session
  bundle_digest : String
}

///|
pub extend Delivery with ToJson::{to_json}

///|
pub fn Session::pin(self : Session, archive : Bundle) -> Delivery raise {
  guard self.template.export_json() == archive.template.export_json() else {
    fail("bundle does not match session template")
  }
  { session: self, bundle_digest: archive.digest, }
}

///|
pub fn Delivery::parse(text : String) -> Delivery raise {
  let input : TaskInput = @json.from_json(
    @json.parse(text, reject_duplicate_keys=true),
  )
  guard input.bundle_digest.length() == 64 &&
    input.bundle_digest.iter().all(c => c.is_ascii_hexdigit()) else {
    fail("invalid bundle digest")
  }
  {
    session: Session::parse(input.session.stringify()),
    bundle_digest: input.bundle_digest,
  }
}

///|
pub fn Delivery::id(self : Delivery) -> String {
  text_digest(self.to_json().stringify())
}

///|
#derive(FromJson, ToJson)
priv struct Claim {
  delivery_id : String
  device_id : String
  seat : String
  status : String
  reason : String
}

///|
pub fn Delivery::reply(
  self : Delivery,
  device : String,
  status : String,
  reason : String,
) -> Json {
  let seat = self.session.targets
    .iter()
    .filter(t => t.device_id == device)
    .next()
  let claim : Claim = {
    delivery_id: self.id(),
    device_id: device,
    seat: match seat {
      Some(t) => t.seat
      None => ""
    },
    status,
    reason,
  }
  @json.to_json(claim)
}

///|
/// A successful claim is final for one immutable delivery, even when an
/// earlier failure arrives later.
pub fn Delivery::summary(self : Delivery, files : Map[String, String]) -> Json {
  let id = self.id()
  let replies : Map[String, Claim] = Map([])
  let rejected = []
  for path, text in files {
    let c : Claim = @json.from_json(
      @json.parse(text, reject_duplicate_keys=true),
    ) catch {
      _ => {
        rejected.push(path)
        continue
      }
    }
    guard c.delivery_id == id &&
      c.status is ("received" | "failed") &&
      self.session.targets.any(t => {
        t.device_id == c.device_id && t.seat == c.seat
      }) else {
      rejected.push(path)
      continue
    }
    if replies.get(c.device_id) is Some(previous) &&
      (
        previous.status == "received" ||
        (c.status == "failed" && previous.reason >= c.reason)
      ) {
      continue
    }
    replies[c.device_id] = c
  }
  rejected.sort()
  let counts = Map([("received", 0), ("pending", 0), ("failed", 0)])
  let rows : Array[Json] = []
  for t in self.session.targets {
    let (status, reason) = match replies.get(t.device_id) {
      Some(c) => (c.status, c.reason)
      None => ("pending", "")
    }
    counts[status] = counts[status] + 1
    rows.push({
      "seat": t.seat,
      "device_id": t.device_id,
      "status": status,
      "reason": reason,
    })
  }
  {
    "delivery_id": id,
    "task_id": self.session.task_id,
    "room": self.session.room,
    "counts": @json.to_json(counts),
    "seats": rows,
    "rejected": @json.to_json(rejected),
  }
}
