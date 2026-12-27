///|
async test "two resource versions coexist and old contents remain verifiable" {
  let dir = @disk.tmpdir(prefix="laborbit-bundle")
  defer @disk.rmdir(dir, recursive=true)
  let t = @lab.CourseTemplate::new("demo", "1", "v1", "0.1.1")
  let file = dir + "/test.txt"
  @disk.write_file(file, "one")
  let original = @bundle.pack(t, dir, dir, ["test.txt"])
  @disk.write_file(file, "two")
  let rejected = try {
    ignore(@bundle.pack(t, dir, dir, ["test.txt"]))
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
  let next = @bundle.pack(
    @lab.CourseTemplate::new("demo", "2", "v2", "0.1.1"),
    dir,
    dir,
    ["test.txt"],
  )
  let first = @bundle.load(original)
  assert_true(first.file("test.txt") == b"one")
  let changed = try {
    @bundle.verify_dir(first, dir)
    false
  } catch {
    _ => true
  }
  assert_true(changed)
  @bundle.verify_dir(@bundle.load(next), dir)
  @disk.remove(file)
  let missing = try {
    @bundle.verify_dir(first, dir)
    false
  } catch {
    _ => true
  }
  assert_true(missing)
}
