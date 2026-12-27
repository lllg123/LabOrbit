///|
#derive(FromJson, ToJson)
priv struct LearningEvent {
  session_id : String
  task_id : String
  course_id : String
  room : String
  student_id : String
  seat : String
  exercise : String
  kind : String
}

///|
/// Emit an explicit learning event. Running the teacher starter never calls this.
pub fn Session::event(
  self : Session,
  exercise : String,
  student_id : String,
  seat : String,
  kind : String,
) -> Json raise {
  validate_identifier("exercise", exercise)
  validate_identifier("student_id", student_id)
  guard self.targets.any(t => t.seat == seat) else { fail("unknown seat") }
  guard kind is ("start" | "verified" | "complete") else {
    fail("invalid checkpoint")
  }
  let item : LearningEvent = {
    session_id: self.session_id,
    task_id: self.task_id,
    course_id: self.template.course_id,
    room: self.room,
    student_id,
    seat,
    exercise,
    kind,
  }
  @json.to_json(item)
}

///|
/// Merge checkpoint evidence by learner and exercise, independently of seat
/// changes, retransmission, receipt order and preflight rounds.
pub fn Session::progress(
  self : Session,
  exercise : String,
  roster : String?,
  sources : Array[String],
) -> Json raise {
  validate_identifier("exercise", exercise)
  let students : Map[String, Bool] = Map([])
  if roster is Some(text) {
    let ids : Array[String] = @json.from_json(@json.parse(text))
    for id in ids {
      validate_identifier("student_id", id)
      guard !students.contains(id) else { fail("duplicate learner") }
      students[id] = true
    }
  }
  let events : Map[(String, String), Bool] = Map([])
  let mut ignored = 0
  for text in sources {
    let value = @json.parse(text, reject_duplicate_keys=true)
    let items = match value {
      Array(rows) => rows
      _ => [value]
    }
    for row in items {
      let e : LearningEvent = @json.from_json(row)
      if e.session_id != self.session_id ||
        e.task_id != self.task_id ||
        e.course_id != self.template.course_id ||
        e.room != self.room ||
        e.exercise != exercise ||
        (roster is Some(_) && !students.contains(e.student_id)) {
        ignored += 1
        continue
      }
      ignore(self.event(e.exercise, e.student_id, e.seat, e.kind))
      students[e.student_id] = true
      events[(e.student_id, e.kind)] = true
    }
  }
  let mut started = 0
  let mut verified = 0
  let mut completed = 0
  let ids = students.keys().to_array()
  ids.sort()
  let rows : Array[Json] = []
  for id in ids {
    let start = events.contains((id, "start"))
    let pass = start && events.contains((id, "verified"))
    let done = pass && events.contains((id, "complete"))
    if start {
      started += 1
    }
    if pass {
      verified += 1
    }
    if done {
      completed += 1
    }
    rows.push({
      "student_id": id,
      "started": start,
      "verified": pass,
      "completed": done,
    })
  }
  let total = if roster is Some(_) {
    @json.to_json(students.length())
  } else {
    Json::null()
  }
  {
    "session_id": self.session_id,
    "task_id": self.task_id,
    "course_id": self.template.course_id,
    "room": self.room,
    "exercise": exercise,
    "total": total,
    "started": started,
    "verified": verified,
    "completed": completed,
    "learners": rows,
    "ignored": ignored,
  }
}
