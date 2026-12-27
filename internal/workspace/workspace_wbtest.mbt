///|
fn lesson(version : String) -> (@lab.Delivery, @lab.Bundle) raise {
  let source =
    #|[{"device_id":"a","room":"A","seat":"01","os":"Linux","software":[]},{"device_id":"b","room":"A","seat":"02","os":"Linux","software":[]},{"device_id":"c","room":"A","seat":"03","os":"Linux","software":[]}]
  let t = @lab.CourseTemplate::new("intro", version, version, "0.1.1")
  let b = @lab.Bundle::new(t, Map([("sub/data", b"test"), ("main", b"abc")]))
  let s = @lab.Inventory::new()
    .with_snapshot(source)
    .session(t, "A", "intro", version, 1)
  (@lab.Delivery::parse(s.pin(b).to_json().stringify()), b)
}

///|
async test "interruption preserves last working version, retry activates once" {
  let dir = @fs.tmpdir(prefix="laborbit-install")
  defer @fs.rmdir(dir, recursive=true)
  let (one, a) = lesson("v1")
  let (two, b) = lesson("v2")
  let pointer = dir + "/current.json"
  activate(one, a, dir)
  let before = @fs.read_file(pointer).text()
  let interrupted = try {
    activate(two, b, dir, copy=(_, temp) => {
      @fs.mkdir(temp)
      @fs.write_file(temp + "/partial", "partial")
      fail("simulated interruption")
    })
    false
  } catch {
    _ => true
  }
  assert_true(interrupted)
  assert_eq(@fs.read_file(pointer).text(), before)
  verify(a, dir + "/" + one.id())
  activate(two, b, dir)
  activate(two, b, dir)
  activate(one, a, dir)
  let history : Array[String] = @json.from_json(
    @json.parse(@fs.read_file(pointer).text()),
  )
  assert_true(history == [one.id(), two.id()])
  verify(b, dir + "/" + two.id())
}

///|
async test "targeting, digest pinning and terminal success per seat" {
  let dir = @fs.tmpdir(prefix="laborbit-report")
  defer @fs.rmdir(dir, recursive=true)
  let (task, archive) = lesson("v1")
  let (_, other) = lesson("v2")
  let root = dir + "/client"
  let file = dir + "/bundle"
  let skipped = claim(task, file, "outsider", root)
  assert_true(skipped is { "status": "skipped", .. })
  assert_false(@fs.exists(root))
  @fs.write_file(file, other.export_json())
  let bad = claim(task, file, "b", root)
  assert_true(bad is { "status": "failed", "reason": "version_mismatch", .. })
  assert_false(@fs.exists(root))
  @fs.write_file(file, archive.export_json())
  let ok = claim(task, file, "a", root)
  assert_true(ok is { "status": "received", .. })
  assert_true(ok == claim(task, file, "a", root))
  let summary = task.summary(
    Map([
      ("a", ok.stringify()),
      ("b", bad.stringify()),
      ("late", task.reply("a", "failed", "earlier").stringify()),
      ("bad", "{"),
    ]),
  )
  assert_true(
    summary
    is {
      "counts": { "received": 1, "pending": 1, "failed": 1, .. },
      "rejected": ["bad"],
      ..
    },
  )
}
