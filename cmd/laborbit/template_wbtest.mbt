///|
async test "published template is exclusive, even if input changes" {
  let dir = @disk.tmpdir(prefix="laborbit")
  defer @disk.rmdir(dir, recursive=true)
  let draft = dir + "/draft.json"
  let (created, text) = run(["template", "new", "intro", "1", "res", "0.1.1"])
  assert_eq(created, 0)
  @disk.write_file(draft, text)
  let (checked, normalized) = run(["template", "validate", draft])
  assert_eq(checked, 0)
  assert_eq(text, normalized)
  let (code, path) = run(["template", "publish", draft, dir])
  assert_eq(code, 0)
  let original = @fs.read_file_to_string(path)
  @disk.write_file(draft, text.replace(old="0.1.1", new="0.1.2"))
  let (again, _) = run(["template", "publish", draft, dir])
  assert_eq(again, 1)
  assert_eq(@fs.read_file_to_string(path), original)
}
