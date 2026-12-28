///|
pub async fn stage(archive : @lab.Bundle, dir : String) -> Unit {
  @fs.mkdir(dir)
  let assets = dir + "/resources"
  @fs.mkdir(assets)
  for path in archive.paths() {
    if path.rev_split_once("/") is Some((parent, _)) {
      @fs.mkdir(
        assets + "/" + parent.to_owned(),
        recursive=true,
        allow_exist=true,
      )
    }
    @fs.write_file(
      assets + "/" + path,
      archive.file(path),
      create_mode=CreateNew,
    )
  }
  @fs.write_file(
    dir + "/template.json",
    archive.template.export_json(),
    create_mode=CreateNew,
  )
  verify(archive, dir)
}

///|
pub async fn verify(archive : @lab.Bundle, dir : String) -> Unit {
  guard @fs.kind(dir, follow_symlink=false) == Directory &&
    @fs.kind(dir + "/resources", follow_symlink=false) == Directory &&
    @fs.kind(dir + "/template.json", follow_symlink=false) == Regular &&
    @fs.read_file(dir + "/template.json").text() ==
    archive.template.export_json() else {
    fail("invalid staged template")
  }
  @bundle.verify_dir(archive, dir + "/resources")
}

///|
async fn activate(
  task : @lab.Delivery,
  archive : @lab.Bundle,
  root : String,
  copy~ : async (@lab.Bundle, String) -> Unit = stage,
) -> Unit {
  @fs.mkdir(root, recursive=true, allow_exist=true)
  let id = task.id()
  let installed = root + "/" + id
  let pointer = root + "/current.json"
  let history : Array[String] = if @fs.exists(pointer) {
    @json.from_json(@json.parse(@fs.read_file(pointer).text()))
  } else {
    []
  }
  guard @env.rand(16) is Some(random) else { fail("missing random source") }
  // Keep the 128-bit temporary name shorter than the installed task ID.
  // Windows may reject a deeply nested staging directory before file writes.
  let nonce = @lab.digest(random)[:32].to_owned()
  if @fs.exists(installed) {
    verify(archive, installed)
    if history.contains(id) {
      return
    }
  } else {
    guard !history.contains(id) else {
      fail("previous installation is missing")
    }
    let temp = root + "/stage-" + nonce
    copy(archive, temp)
    @fs.rename(temp, installed, replace=false)
  }
  let next = root + "/next-" + nonce
  history.push(id)
  @fs.write_file(
    next,
    @json.to_json(history).stringify(),
    create_mode=CreateNew,
  )
  @fs.rename(next, pointer, replace=true)
}

///|
/// Work inside a dedicated per-device root. Do not touch student files.
pub async fn claim(
  task : @lab.Delivery,
  file : String,
  device : String,
  root : String,
) -> Json {
  if !task.session.targets.any(t => t.device_id == device) {
    return task.reply(device, "skipped", "not_targeted")
  }
  let archive = @bundle.load(file) catch {
    _ => return task.reply(device, "failed", "invalid_bundle")
  }
  if archive.digest != task.bundle_digest ||
    archive.template.export_json() != task.session.template.export_json() {
    return task.reply(device, "failed", "version_mismatch")
  }
  activate(task, archive, root) catch {
    _ => return task.reply(device, "failed", "install_failed")
  }
  task.reply(device, "received", "verified")
}
