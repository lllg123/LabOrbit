///|
test "parse a version line without capturing paths or feature flags" {
  let text = "moon  0.1.20261104 (build) C:/Users/example/moon.exe\r\nFeature flags enabled: x"
  assert_true(parse_version(text) is Available("0.1.20261104"))
  for
    bad in [
      "", "moon", "moonc 0.1.1", "moon a.b.c", "moon 0..1", "moon 0.1.1/path",
    ] {
    assert_true(parse_version(bad) is Unparseable)
  }
}

///|
async test "missing executable, timeout, bad output and nonzero exit stay distinct" {
  let absent = read_moon(5000, () => {
    let (code, stdout, _) = @process.collect_output(
      "laborbit-test-missing-moon-33915",
      ["version"],
    )
    (code, stdout.text())
  })
  assert_eq(absent.status(), "missing")
  let slow = read_moon(10, () => {
    @async.sleep(1000)
    (0, "moon 0.1.1")
  })
  assert_eq(slow.status(), "timeout")
  assert_eq(read_moon(5000, () => (0, "bad")).status(), "unparseable")
  assert_eq(read_moon(5000, () => (1, "moon 0.1.1")).status(), "failed")
}

///|
async test "workspace check distinguishes absent paths and regular files" {
  let dir = @fs.tmpdir(prefix="laborbit-probe")
  defer @fs.rmdir(dir, recursive=true)
  assert_true(workspace_fact(dir) is Directory)
  let file = dir + "/test.txt"
  assert_true(workspace_fact(file) is Missing)
  @fs.write_file(file, "keep")
  assert_true(workspace_fact(file) is NotDirectory)
  assert_eq(@fs.read_file(file).text(), "keep")
}
