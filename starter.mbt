///|
/// A successful preflight alone cannot make a failed starter ready.
pub fn Session::starter_receipt(
  self : Session,
  facts : Snapshot,
  step : String,
  reason : String,
) -> Json raise {
  let base = self.receipt(facts)
  guard base is Object(fields) && fields.get("reasons") is Some(Array(reasons)) else {
    fail("invalid receipt")
  }
  fields["checks"] = @json.to_json(self.template.check(facts).checks)
  fields["stage"] = Json::string(step)
  fields["starter_reason"] = Json::string(reason)
  if reason != "passed" && reason != "blocked" {
    reasons.push(Json::string(reason))
    fields["status"] = Json::string(
      if reason is ("run_timeout" | "execution_failed") {
        "unknown"
      } else {
        "fail"
      },
    )
  }
  base
}
