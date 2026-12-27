///|
/// A template contains declarative checks only, never commands.
#derive(FromJson, ToJson)
pub struct Requirement {
  key : String
  expected : String
  required : Bool
}

///|
pub extend Requirement with @json.FromJson::{from_json}

///|
pub extend Requirement with ToJson::{to_json}

///|
pub(all) suberror TemplateError {
  InvalidTemplate(String)
}

///|
/// Validated schema v1. Check order is the classroom report order.
#derive(ToJson)
pub struct CourseTemplate {
  schema_version : Int32
  course_id : String
  template_version : String
  resource_version : String
  checks : ReadOnlyArray[Requirement]
}

///|
pub extend CourseTemplate with ToJson::{to_json}

///|
fn validate_identifier(
  field : String,
  value : String,
) -> Unit raise TemplateError {
  guard !value.is_empty() &&
    value.length() <= 80 &&
    value
    .iter()
    .all(c => {
      c.is_ascii_alphabetic() ||
      c.is_ascii_digit() ||
      c == '-' ||
      c == '_' ||
      c == '.'
    }) &&
    !value.has_prefix(".") &&
    !value.has_suffix(".") else {
    raise InvalidTemplate(
      field + ": expected a 1-80 character ASCII identifier",
    )
  }
}

///|
#derive(FromJson)
priv struct TemplateInput {
  schema_version : Int32
  course_id : String
  template_version : String
  resource_version : String
  checks : Array[Requirement]
}

///|
fn validate_template(
  input : TemplateInput,
) -> CourseTemplate raise TemplateError {
  guard input.schema_version == 1 else {
    raise InvalidTemplate("schema_version: only 1 is supported")
  }
  validate_identifier("course_id", input.course_id)
  validate_identifier("template_version", input.template_version)
  validate_identifier("resource_version", input.resource_version)
  let seen : Map[String, Int32] = Map([])
  let mut has_required = false
  for i, item in input.checks {
    let field = "checks[\{i}]"
    if seen.get(item.key) is Some(first) {
      raise InvalidTemplate(field + ".key: duplicate of checks[\{first}]")
    }
    seen[item.key] = i
    let allowed = match item.key {
      "moon.version" =>
        !item.expected.is_empty() &&
        item.expected.iter().all(c => c.is_ascii_graphic())
      "workspace" => item.expected == "directory"
      "os" => item.expected is ("Windows" | "Linux" | "macOS")
      _ => raise InvalidTemplate(field + ".key: unsupported check")
    }
    guard allowed else {
      raise InvalidTemplate(field + ".expected: invalid value for " + item.key)
    }
    has_required = has_required || item.required
  }
  guard has_required else {
    raise InvalidTemplate("checks: at least one required check is needed")
  }
  {
    schema_version: 1,
    course_id: input.course_id,
    template_version: input.template_version,
    resource_version: input.resource_version,
    checks: ReadOnlyArray::from_array(input.checks[:]),
  }
}

///|
/// Create a MoonBit class with two required checks and a Windows recommendation.
pub fn CourseTemplate::new(
  course_id : String,
  template_version : String,
  resource_version : String,
  moon_version : String,
) -> CourseTemplate raise TemplateError {
  validate_template({
    schema_version: 1,
    course_id,
    template_version,
    resource_version,
    checks: [
      { key: "moon.version", expected: moon_version, required: true, },
      { key: "workspace", expected: "directory", required: true, },
      { key: "os", expected: "Windows", required: false, },
    ],
  })
}

///|
/// Load a JSON template and reject ambiguous or unsupported definitions.
///
/// ```mbt check
/// test {
///   let t = @laborbit.CourseTemplate::new("intro", "1", "r1", "0.1.20261104")
///   let restored = @laborbit.CourseTemplate::parse(t.export_json())
///   assert_eq(restored.resource_version, "r1")
/// }
/// ```
pub fn CourseTemplate::parse(
  source : String,
) -> CourseTemplate raise TemplateError {
  let value = @json.parse(source, reject_duplicate_keys=true) catch {
    e => raise InvalidTemplate("invalid JSON: " + e.to_string())
  }
  let input : TemplateInput = @json.from_json(value) catch {
    e => raise InvalidTemplate(e.to_string())
  }
  guard value is Object(fields) && fields.length() == 5 else {
    raise InvalidTemplate("unexpected template fields")
  }
  if fields.get("checks") is Some(Array(checks)) {
    for i, row in checks {
      guard row is Object(item) && item.length() == 3 else {
        raise InvalidTemplate("checks[\{i}]: unexpected fields")
      }
    }
  }
  validate_template(input)
}

///|
/// Return formatted JSON suitable for publishing or editing.
pub fn CourseTemplate::export_json(self : CourseTemplate) -> String {
  self.to_json().stringify(indent=2)
}
