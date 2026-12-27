///|
test "immutable archive roundtrips binary data and detects tampering" {
  let t = @laborbit.CourseTemplate::new("lab", "1", "r1", "0.1.1")
  let b = @laborbit.Bundle::new(
    t,
    Map([("test/file.bin", b"\x00\xff"), ("main", b"abc")]),
  )
  let source = b.export_json()
  let copy = @laborbit.Bundle::parse(source)
  assert_eq(copy.digest, b.digest)
  assert_true(copy.file("test/file.bin") == b"\x00\xff")
  for
    bad in [
      source.replace(old="YWJj", new="YWJk"),
      source.replace(old="test/file.bin", new="../file.bin"),
      source.replace(old="r1", new="r2"),
    ] {
    let rejected = try {
      ignore(@laborbit.Bundle::parse(bad))
      false
    } catch {
      _ => true
    }
    assert_true(rejected)
  }
}

///|
test "reject traversal, drive names, ambiguous paths and reserved devices" {
  for
    name in [
      "../out", "/absolute", "foo//bar", "a\\b", "C:foo", "CON.txt", "file.", "a/./b",
      "",
    ] {
    let rejected = try {
      @laborbit.validate_path(name)
      false
    } catch {
      _ => true
    }
    assert_true(rejected)
  }
}
