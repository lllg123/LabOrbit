///|
async test "preview is read only, confirmation restores only managed files and repeats do nothing" {
  let root = @fs.tmpdir(prefix="laborbit-preview")
  defer @fs.rmdir(root, recursive=true)
  let (_, archive) = lesson("one")
  let dir = root + "/active"
  stage(archive, dir)
  let student = dir + "/resources/my-work.mbt"
  @fs.write_file(student, b"\x00\xffwork")
  @fs.remove(dir + "/resources/main")
  @fs.write_file(dir + "/template.json", "edited")
  let before = @fs.readdir(dir, include_hidden=true, sort=true)
  let mut calls = 0
  let run : async () -> Json = () => {
    calls += 1
    { "status": "pass", "starter_reason": "passed" }
  }
  let preview = repair(archive, dir, false, run)
  assert_true(preview is { "status": "preview", "changes": [_, _], .. })
  assert_true(before == @fs.readdir(dir, include_hidden=true, sort=true))
  assert_false(@fs.exists(dir + "/resources/main"))
  assert_eq(calls, 0)
  let result = repair(archive, dir, true, run)
  guard result is { "status": "repaired", "backup": String(folder), .. } else {
    fail("repair failed")
  }
  assert_eq(@fs.read_file(dir + "/" + folder + "/old-0").text(), "edited")
  verify(archive, dir)
  assert_true(@fs.read_file(student).binary() == b"\x00\xffwork")
  assert_true(repair(archive, dir, true, run) is { "status": "unchanged", .. })
  assert_eq(calls, 1)
}

///|
async test "failed recheck restores old bytes and removes newly created paths" {
  let root = @fs.tmpdir(prefix="laborbit-rollback")
  defer @fs.rmdir(root, recursive=true)
  let (_, archive) = lesson("one")
  let dir = root + "/active"
  stage(archive, dir)
  @fs.rmdir(dir + "/resources/sub", recursive=true)
  @fs.write_file(dir + "/resources/main", "original")
  @fs.write_file(dir + "/resources/work", "mine")
  let result = repair(archive, dir, true, () => {
    "status": "fail",
    "starter_reason": "compile_error",
  })
  assert_true(result is { "status": "rolled_back", .. })
  assert_false(@fs.exists(dir + "/resources/sub"))
  assert_eq(@fs.read_file(dir + "/resources/main").text(), "original")
  assert_eq(@fs.read_file(dir + "/resources/work").text(), "mine")
}
