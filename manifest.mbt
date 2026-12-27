///|
pub fn digest(data : Bytes) -> String {
  @crypto.bytes_to_hex_string(@crypto.sha256(data))
}

///|
pub fn text_digest(text : String) -> String {
  digest(@utf8.encode(text))
}

///|
/// Reject ambiguous Windows names as well as absolute and parent paths.
pub fn validate_path(path : String) -> Unit raise {
  for part in path.split("/") {
    let name = part.to_owned()
    guard !name.is_empty() &&
      !name.has_prefix(".") &&
      !name.has_suffix(".") &&
      name
      .iter()
      .all(c => {
        c.is_ascii_alphabetic() ||
        c.is_ascii_digit() ||
        c == '.' ||
        c == '-' ||
        c == '_'
      }) else {
      fail("unsafe resource path: " + path)
    }
    let stem = name.to_lower().split(".").to_array()[0]
    if stem is ("con" | "prn" | "aux" | "nul") ||
      (stem.length() == 4 && (stem.has_prefix("com") || stem.has_prefix("lpt"))) {
      fail("reserved resource path: " + path)
    }
  }
}

///|
#derive(FromJson, ToJson)
priv struct Entry {
  path : String
  sha256 : String
  size : Int32
}

///|
#derive(FromJson)
priv struct ArchiveInput {
  template : Json
  entries : Array[Entry]
  payload : Map[String, String]
  digest : String
}

///|
/// A verified archive. Payloads are immutable bytes, not executable commands.
pub struct Bundle {
  template : CourseTemplate
  manifest : Json
  digest : String
  priv files : Map[String, Bytes]
}

///|
pub fn Bundle::paths(self : Bundle) -> Array[String] {
  let paths = self.files.keys().to_array()
  paths.sort()
  paths
}

///|
pub fn Bundle::file(self : Bundle, path : String) -> Bytes raise {
  guard self.files.get(path) is Some(data) else {
    fail("missing file: " + path)
  }
  data
}

///|
pub fn Bundle::new(
  template : CourseTemplate,
  files : Map[String, Bytes],
) -> Bundle raise {
  guard !files.is_empty() else { fail("empty resource set") }
  let paths = files.keys().to_array()
  paths.sort_by_key(p => p.to_lower())
  let names = Map([])
  let entries : Array[Entry] = []
  for path in paths {
    validate_path(path)
    let key = path.to_lower()
    guard !names.contains(key) else { fail("duplicate path: " + path) }
    let mut prefix = ""
    for part in key.split("/") {
      guard !names.contains(prefix) else {
        fail("file used as parent: " + path)
      }
      prefix = if prefix.is_empty() {
        part.to_owned()
      } else {
        prefix + "/" + part.to_owned()
      }
    }
    names[key] = true
    entries.push({
      path,
      sha256: digest(files[path]),
      size: files[path].length(),
    })
  }
  let manifest : Json = {
    "template": template.to_json(),
    "entries": @json.to_json(entries),
  }
  {
    template,
    manifest,
    digest: text_digest(manifest.stringify()),
    files: files.copy(),
  }
}

///|
pub fn Bundle::export_json(self : Bundle) -> String {
  let payload = Map([])
  for path in self.paths() {
    payload[path] = @base64.encode(self.files[path])
  }
  let copy = match self.manifest {
    Object(fields) => fields.copy()
    _ => Map([])
  }
  copy["payload"] = @json.to_json(payload)
  copy["digest"] = Json::string(self.digest)
  Json::object(copy).stringify(indent=2)
}

///|
pub fn Bundle::parse(source : String) -> Bundle raise {
  let input : ArchiveInput = @json.from_json(
    @json.parse(source, reject_duplicate_keys=true),
  )
  guard input.entries.length() == input.payload.length() else {
    fail("file count mismatch")
  }
  let files = Map([])
  for entry in input.entries {
    validate_path(entry.path)
    guard !files.contains(entry.path) &&
      input.payload.get(entry.path) is Some(encoded) else {
      fail("duplicate or missing file: " + entry.path)
    }
    let data = @base64.decode(encoded)
    guard data.length() == entry.size && digest(data) == entry.sha256 else {
      fail("changed file: " + entry.path)
    }
    files[entry.path] = data
  }
  let archive = Bundle::new(
    CourseTemplate::parse(input.template.stringify()),
    files,
  )
  guard archive.digest == input.digest else { fail("manifest digest mismatch") }
  archive
}
