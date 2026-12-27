///|
async fn kind(path : String) -> @fs.FileKind? {
  Some(@fs.kind(path, follow_symlink=false)) catch {
    @os_error.OSError(_) as e if e.is_ENOENT() => None
    e => raise e
  }
}

///|
async fn inspect_file(dir : String, path : String) -> Bytes? {
  let mut cursor = dir
  for part in path.split("/") {
    guard kind(cursor) is Some(Directory) else {
      fail("unsafe resource directory: " + path)
    }
    cursor = cursor + "/" + part.to_owned()
    if kind(cursor) is None {
      return None
    }
  }
  guard kind(cursor) is Some(Regular) else { fail("unsafe resource: " + path) }
  Some(@fs.read_file(cursor).binary())
}

///|
priv struct Change {
  path : String
  before : Bytes?
  after : Bytes
}

///|
async fn parents(dir : String, path : String, created : Array[String]) -> Unit {
  let mut parent = dir
  for part in path.split("/") {
    guard kind(parent) is Some(Directory) else { fail("unsafe parent") }
    parent = parent + "/" + part.to_owned()
    if parent != dir + "/" + path && kind(parent) is None {
      @fs.mkdir(parent)
      created.push(parent)
    }
  }
}

///|
/// Backup before replacing any file. Keep the backup after successful repairs.
pub async fn repair(
  archive : @lab.Bundle,
  dir : String,
  confirm : Bool,
  recheck : async () -> Json,
) -> Json {
  let changes : Array[Change] = []
  let plan : Array[Json] = []
  for path, after in archive.managed_files() {
    let before = inspect_file(dir, path)
    if before == Some(after) {
      continue
    }
    changes.push({ path, before, after, })
    let action = if before is None {
      "restore_missing"
    } else {
      "replace_changed"
    }
    plan.push({ "path": path, "action": action })
  }
  if changes.is_empty() {
    return { "status": "unchanged", "changes": plan }
  }
  if !confirm {
    return { "status": "preview", "changes": plan }
  }
  guard @env.rand(16) is Some(random) else { fail("missing random source") }
  let name = ".backup-" + @lab.digest(random)
  let backup = dir + "/" + name
  @fs.mkdir(backup)
  @fs.write_file(
    backup + "/plan.json",
    Json::array(plan).stringify(),
    create_mode=CreateNew,
  )
  for i, change in changes {
    if change.before is Some(bytes) {
      @fs.write_file(backup + "/old-\{i}", bytes, create_mode=CreateNew)
    }
    @fs.write_file(backup + "/new-\{i}", change.after, create_mode=CreateNew)
  }
  let created = []
  let mut applied = 0
  let mut report : Json = Json::null()
  let ok = try {
    for i, change in changes {
      guard inspect_file(dir, change.path) == change.before else {
        fail("resource changed during repair")
      }
      parents(dir, change.path, created)
      @fs.rename(
        backup + "/new-\{i}",
        dir + "/" + change.path,
        replace=change.before is Some(_),
      )
      applied += 1
    }
    verify(archive, dir)
    report = recheck()
    report is { "status": "pass", "starter_reason": "passed", .. }
  } catch {
    _ => false
  }
  if !ok {
    for i = applied - 1; i >= 0; i = i - 1 {
      let change = changes[i]
      guard inspect_file(dir, change.path) == Some(change.after) else {
        fail("concurrent change, preserve backup: " + name)
      }
      let path = dir + "/" + change.path
      if change.before is Some(_) {
        @fs.rename(backup + "/old-\{i}", path, replace=true)
      } else {
        @fs.remove(path)
      }
    }
    for i = created.length() - 1; i >= 0; i = i - 1 {
      @fs.rmdir(created[i])
    }
    @fs.rmdir(backup, recursive=true)
    return { "status": "rolled_back", "changes": plan, "recheck": report }
  }
  { "status": "repaired", "backup": name, "changes": plan, "recheck": report }
}
