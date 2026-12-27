///|
fn read_template(path : String) -> @lab.CourseTemplate raise @lab.TemplateError {
  let text = @fs.read_file_to_string(path) catch {
    _ => raise @lab.InvalidTemplate("Cannot read template: " + path)
  }
  @lab.CourseTemplate::parse(text) catch {
    @lab.InvalidTemplate(reason) =>
      raise @lab.InvalidTemplate(path + ": " + reason)
  }
}

///|
async fn publish_template(file : String, dir : String) -> (Int32, String) {
  let template = read_template(file) catch {
    @lab.InvalidTemplate(reason) => return (1, reason)
  }
  let path = dir +
    "/" +
    template.course_id +
    "@" +
    template.template_version +
    ".json"
  // Exclusive creation also protects a concurrent publisher of this version.
  @disk.write_file(path, template.export_json() + "\n", create_mode=CreateNew) catch {
    _ =>
      return (
        1,
        "Cannot create " +
        path +
        ". Use a new version and an existing writable directory.",
      )
  }
  (0, path)
}
