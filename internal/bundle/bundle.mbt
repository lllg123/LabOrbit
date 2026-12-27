///|
async fn read(root : String, path : String) -> Bytes {
  @lab.validate_path(path)
  let mut cursor = root
  for part in path.split("/") {
    cursor = cursor + "/" + part.to_owned()
    guard @fs.kind(cursor, follow_symlink=false) != SymLink else {
      fail("symbolic link: " + path)
    }
  }
  guard @fs.kind(cursor) == Regular else { fail("not a file: " + path) }
  @fs.read_file(cursor).binary()
}

///|
pub async fn load(path : String) -> @lab.Bundle {
  @lab.Bundle::parse(@fs.read_file(path).text())
}

///|
pub async fn verify_dir(archive : @lab.Bundle, root : String) -> Unit {
  for path in archive.paths() {
    guard read(root, path) == archive.file(path) else {
      fail("changed file: " + path)
    }
  }
}

///|
pub async fn pack(
  template : @lab.CourseTemplate,
  source : String,
  store : String,
  paths : ArrayView[String],
) -> String {
  let files = Map([])
  for path in paths {
    guard !files.contains(path) else { fail("duplicate resource: " + path) }
    files[path] = read(source, path)
  }
  let archive = @lab.Bundle::new(template, files)
  let target = store +
    "/" +
    template.course_id +
    "@" +
    template.resource_version +
    ".bundle.json"
  @fs.write_file(target, archive.export_json(), create_mode=CreateNew)
  target
}
