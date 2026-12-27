///|
#derive(FromJson)
pub struct SeatResult {
  seat : String
  device_id : String
  status : String
  reasons : Array[String]
}

///|
pub extend SeatResult with @json.FromJson::{from_json}

///|
#derive(FromJson)
pub struct LearnerResult {
  student_id : String
  started : Bool
  verified : Bool
  completed : Bool
}

///|
pub extend LearnerResult with @json.FromJson::{from_json}

///|
#derive(FromJson)
priv struct LearningSummary {
  session_id : String
  task_id : String
  course_id : String
  room : String
  exercise : String
  total : Json
  learners : Array[LearnerResult]
  started : Int32
  verified : Int32
  completed : Int32
}

///|
pub struct Issue {
  code : String
  current : Array[String]
  cumulative : Array[String]
}

///|
pub struct ClassReport {
  session : Session
  exercise : String
  seats : Array[SeatResult]
  learners : Array[LearnerResult]
  total : Int32?
  started : Int32
  verified : Int32
  completed : Int32
  issues : Array[Issue]
  damaged : Int32
  ignored : Int32
}

///|
fn record_issue(
  index : Map[String, Map[String, String]],
  code : String,
  device : String,
  seat : String,
) -> Unit {
  if !index.contains(code) {
    index[code] = Map([])
  }
  index[code][device] = seat
}

///|
fn affected(
  index : Map[String, Map[String, String]],
  code : String,
) -> Array[String] {
  let seats = index.get(code).unwrap_or(Map([])).values().to_array()
  seats.sort()
  seats
}

///|
/// Use C07 resolution for the current round. For history count each device
/// once per reason in this room and class, including previous rounds.
pub fn Session::report(
  self : Session,
  progress : String,
  files : Map[String, String],
) -> ClassReport raise {
  let p : LearningSummary = @json.from_json(
    @json.parse(progress, reject_duplicate_keys=true),
  )
  guard p.course_id == self.template.course_id &&
    p.session_id == self.session_id &&
    p.room == self.room &&
    p.task_id == self.task_id else {
    fail("progress belongs to a different session")
  }
  let total : Int32? = if p.total is Null {
    None
  } else {
    Some(@json.from_json(p.total))
  }
  if total is Some(n) && n != p.learners.length() {
    fail("roster count mismatch")
  }
  let ids = Map([])
  for row in p.learners {
    guard !ids.contains(row.student_id) &&
      (!row.verified || row.started) &&
      (!row.completed || row.verified) else {
      fail("invalid checkpoint data")
    }
    ids[row.student_id] = true
  }
  guard p.started == p.learners.filter(r => r.started).length() &&
    p.verified == p.learners.filter(r => r.verified).length() &&
    p.completed == p.learners.filter(r => r.completed).length() else {
    fail("invalid learning totals")
  }
  guard self.aggregate(files)
    is { "seats": rows, "damaged": Array(bad), "ignored": Array(skipped), .. } else {
    fail("invalid seat report")
  }
  let seats : Array[SeatResult] = @json.from_json(rows)
  let current = Map([])
  let history = Map([])
  for row in seats {
    for reason in row.reasons {
      record_issue(current, reason, row.device_id, row.seat)
    }
  }
  for _, text in files {
    let r = decode_receipt(text) catch { _ => continue }
    if r.session_id != self.session_id ||
      r.course_id != self.template.course_id ||
      r.room != self.room ||
      r.round < 1 ||
      (
        r.task_id == self.task_id &&
        (r.round > self.round || (r.round == self.round && !matches(self, r)))
      ) {
      continue
    }
    guard self.targets
      .iter()
      .filter(t => t.device_id == r.device_id && t.seat == r.seat)
      .next()
      is Some(_) else {
      continue
    }
    for code in r.reasons {
      record_issue(history, code, r.device_id, r.seat)
    }
  }
  let issues : Array[Issue] = []
  for code, _ in history {
    issues.push({
      code,
      current: affected(current, code),
      cumulative: affected(history, code),
    })
  }
  issues.sort_by_key(x => (-x.current.length(), -x.cumulative.length(), x.code))
  {
    session: self,
    exercise: p.exercise,
    seats,
    learners: p.learners,
    total,
    started: p.started,
    verified: p.verified,
    completed: p.completed,
    issues,
    damaged: bad.length(),
    ignored: skipped.length(),
  }
}
