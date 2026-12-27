///|
/// Only these files belong to the published course. Unlisted files never
/// appear in a repair plan, even when stored beside a teacher file.
pub fn Bundle::managed_files(self : Bundle) -> Map[String, Bytes] raise {
  let files = Map([("template.json", @utf8.encode(self.template.export_json()))])
  for path in self.paths() {
    files["resources/" + path] = self.file(path)
  }
  files
}
