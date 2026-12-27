///|
fn parse_version(output : String) -> @lab.MoonFact {
  guard output.trim().split("\n").next() is Some(line) else {
    return Unparseable
  }
  let parts = line.trim().split(" ").filter(s => !s.is_empty()).to_array()
  guard parts is ["moon", version, ..] else { return Unparseable }
  let segments = version.split(".").to_array()
  guard segments.length() == 3 &&
    segments.all(s => !s.is_empty() && s.iter().all(c => c.is_ascii_digit())) else {
    return Unparseable
  }
  Available(version.to_owned())
}

///|
async fn read_moon(
  timeout_ms : Int32,
  execute : async () -> (Int32, String),
) -> @lab.MoonFact {
  let result = @async.with_timeout_opt(timeout_ms, execute) catch {
    @os_error.OSError(_) as err if err.is_ENOENT() => return Missing
    _ => return Failed
  }
  match result {
    None => TimedOut
    Some((0, output)) => parse_version(output)
    Some(_) => Failed
  }
}

///|
async fn workspace_fact(path : String) -> @lab.WorkspaceFact {
  let kind = @fs.kind(path) catch {
    @os_error.OSError(_) as err if err.is_ENOENT() => return Missing
    @os_error.OSError(_) as err if err.is_ENOTDIR() => return NotDirectory
    _ => return Unknown
  }
  match kind {
    Directory => Directory
    Unknown => Unknown
    _ => NotDirectory
  }
}

///|
/// Run the fixed tool probe in the current environment, never in the supplied
/// course directory. Only inspect the metadata of that directory.
pub async fn collect(
  device : String,
  room : String,
  seat : String,
  path : String,
) -> @lab.Snapshot {
  let os = match @async.platform {
    Windows => "Windows"
    Linux => "Linux"
    MacOS => "macOS"
  }
  let moon = read_moon(5000, () => {
    let (code, stdout, _) = @process.collect_output("moon", ["version"])
    (code, stdout.text())
  })
  let workspace = workspace_fact(path)
  @lab.Snapshot::new(
    device_id=device,
    room~,
    seat~,
    os~,
    moon~,
    workspace~,
    observed_at_ms=@env.now(),
  )
}
