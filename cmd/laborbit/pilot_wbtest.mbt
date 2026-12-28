///|
/// Reproduce the USB hand-off using only independently copied files.
/// A failed copy must not count as a successful claim or create an install.
async test "offline hand-off retries a truncated copy and separates claim from readiness" {
  let dir = @disk.tmpdir(prefix="laborbit-pilot")
  defer @disk.rmdir(dir, recursive=true)
  let teacher = dir + "/teacher"
  let student = dir + "/student"
  @disk.mkdir(teacher)
  @disk.mkdir(student)
  let inventory =
    #|[{"device_id":"pc","room":"A","seat":"01","os":"Windows","software":[]}]
  let t = @lab.CourseTemplate::new("intro", "1", "resources", "0.1.1")
  let s = @lab.Inventory::new()
    .with_snapshot(inventory)
    .session(t, "A", "pilot", "one", 1)
  let session = teacher + "/session.json"
  @disk.write_file(session, s.to_json().stringify())
  @disk.write_file(teacher + "/course.json", "{}")
  let source = @bundle.pack(t, teacher, teacher, ["course.json"])
  let (code, path) = run(["publish", session, source, teacher])
  assert_eq(code, 0)
  let task = student + "/task.json"
  let file = student + "/copy.json"
  let root = student + "/workspace"
  @disk.write_file(task, @disk.read_file(path))
  @disk.write_file(file, "{")
  let (_, failed) = run(["claim", task, file, "pc", root])
  assert_true(
    @json.parse(failed)
    is { "status": "failed", "reason": "invalid_bundle", .. },
  )
  assert_false(@disk.exists(root))
  @disk.write_file(file, @disk.read_file(source))
  let (_, received) = run(["claim", task, file, "pc", root])
  guard @json.parse(received)
    is { "status": "received", "delivery_id": String(id), .. } else {
    fail("delivery unsuccessful " + received)
  }
  let history : Array[String] = @json.from_json(
    @json.parse(@disk.read_file(root + "/current.json").text()),
  )
  assert_true(history == [id])
  // Losing the share after activation must leave the local copy intact.
  let work = root + "/" + id + "/exercise.mbt"
  @disk.write_file(work, "student work")
  let pointer = @disk.read_file(root + "/current.json").text()
  let unavailable = teacher + "/offline/bundle.json"
  let (_, offline) = run(["claim", task, unavailable, "pc", root])
  assert_true(
    @json.parse(offline)
    is { "status": "failed", "reason": "invalid_bundle", .. },
  )
  let (error, _) = run(["repair", task, unavailable, "pc", root, "--confirm"])
  assert_eq(error, 1)
  assert_true(@disk.read_file(root + "/current.json").text() == pointer)
  assert_eq(@disk.read_file(work).text(), "student work")
  let (_, retried) = run(["claim", task, file, "pc", root])
  assert_true(@json.parse(retried) is { "status": "received", .. })
  assert_true(@disk.read_file(root + "/current.json").text() == pointer)
  assert_eq(@disk.read_file(work).text(), "student work")
  let returned = teacher + "/claim.json"
  @disk.write_file(returned, received)
  let (_, summary) = run(["deliveries", path, returned])
  assert_true(@json.parse(summary) is { "counts": { "received": 1, .. }, .. })
  let (_, seats) = run(["aggregate", session, returned])
  assert_true(
    @json.parse(seats)
    is { "reported": 0, "damaged": [_], "counts": { "unreported": 1, .. }, .. },
  )
}
