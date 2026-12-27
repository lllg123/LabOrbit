///|
#derive(FromJson, ToJson)
priv struct Receipt {
  session_id : String
  task_id : String
  round : Int32
  room : String
  course_id : String
  template_version : String
  resource_version : String
  device_id : String
  seat : String
  observed_at_ms : UInt64
  status : String
  reasons : Array[String]
}

///|
fn matches(s : Session, r : Receipt) -> Bool {
  s.session_id == r.session_id &&
  s.task_id == r.task_id &&
  s.round == r.round &&
  s.room == r.room &&
  s.template.course_id == r.course_id &&
  s.template.template_version == r.template_version &&
  s.template.resource_version == r.resource_version &&
  s.targets.any(t => t.device_id == r.device_id && t.seat == r.seat)
}

///|
/// Bind a raw C05 snapshot to the selected round at the point of collection.
pub fn Session::receipt(self : Session, snapshot : Snapshot) -> Json raise {
  let report = self.template.check(snapshot)
  let r : Receipt = {
    session_id: self.session_id,
    task_id: self.task_id,
    round: self.round,
    room: report.room,
    course_id: report.course_id,
    template_version: report.template_version,
    resource_version: report.resource_version,
    device_id: report.device_id,
    seat: report.seat,
    observed_at_ms: report.observed_at_ms,
    status: report.status,
    reasons: report.checks
    .iter()
    .filter(c => c.status != "pass")
    .map(c => c.reason)
    .to_array(),
  }
  guard matches(self, r) else { fail("device is outside this roster") }
  @json.to_json(r)
}

///|
fn decode_receipt(text : String) -> Receipt raise {
  let r : Receipt = @json.from_json(
    @json.parse(text, reject_duplicate_keys=true),
  )
  guard r.observed_at_ms > 0UL &&
    r.status is ("pass" | "fail" | "unknown") &&
    (r.status == "pass" || !r.reasons.is_empty()) else {
    fail("invalid result")
  }
  r
}

///|
/// File names identify bad inputs. Use the newest observation per seat.
/// On tied timestamps, prefer a confirmed failure over uncertainty or success.
pub fn Session::aggregate(self : Session, files : Map[String, String]) -> Json {
  let latest : Map[String, Receipt] = Map([])
  let damaged = []
  let ignored = []
  for name, text in files {
    let r = decode_receipt(text) catch {
      _ => {
        damaged.push(name)
        continue
      }
    }
    if !matches(self, r) {
      ignored.push(name)
      continue
    }
    if latest.get(r.device_id) is Some(old) {
      if old.observed_at_ms > r.observed_at_ms {
        continue
      }
      if old.observed_at_ms == r.observed_at_ms {
        let rank = fn(status) {
          match status {
            "fail" => 2
            "unknown" => 1
            _ => 0
          }
        }
        if (rank(old.status), @json.to_json(old).stringify()) >=
          (rank(r.status), @json.to_json(r).stringify()) {
          continue
        }
      }
    }
    latest[r.device_id] = r
  }
  damaged.sort()
  ignored.sort()
  let seats : Array[Json] = []
  let issues = []
  let counts = Map([("pass", 0), ("fail", 0), ("unknown", 0), ("unreported", 0)])
  for t in self.targets {
    let (status, reasons) = match latest.get(t.device_id) {
      Some(r) => (r.status, r.reasons)
      None => ("unreported", [])
    }
    counts[status] = counts[status] + 1
    let row : Json = {
      "seat": t.seat,
      "device_id": t.device_id,
      "status": status,
      "reasons": @json.to_json(reasons),
    }
    seats.push(row)
    if status != "pass" || !reasons.is_empty() {
      issues.push(row)
    }
  }
  {
    "session_id": self.session_id,
    "task_id": self.task_id,
    "round": self.round,
    "room": self.room,
    "total": self.targets.length(),
    "reported": latest.length(),
    "counts": @json.to_json(counts),
    "seats": seats,
    "issues": issues,
    "damaged": @json.to_json(damaged),
    "ignored": @json.to_json(ignored),
  }
}
