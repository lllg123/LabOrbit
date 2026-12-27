///|
async fn post(url : String, key : String, body : String) -> String {
  let (response, data) = @http.post(url, body, headers={
    "Content-Type": "application/json",
    "Authorization": "Bearer " + key,
  })
  guard response.code == 200 else { fail("provider rejected request") }
  guard @json.parse(data.text())
    is {
      "choices": [{ "message": { "content": String(message), .. }, .. }, ..],
      ..
    } &&
    !message.trim().is_empty() else {
    fail("invalid answer")
  }
  message
}

///|
pub async fn tutor(
  source : String,
  url : String,
  model : String,
  key : String,
  confirm : String?,
  timeout~ : Int32 = 180000,
  send~ : async (String, String, String) -> String = post,
) -> Json {
  let offline = @lab.diagnose(source)
  let body = @lab.tutor_body(source, model)
  let token = @lab.text_digest(url + "\n" + body.stringify())
  let fallback = fn(reason : String) -> Json {
    { "mode": "offline", "reason": reason, "local": offline }
  }
  if confirm is None {
    return {
      "mode": "preview",
      "endpoint": if url.contains_any(chars="@?#\r\n\\ ") {
        "invalid endpoint"
      } else {
        url
      },
      "body": body,
      "confirm": token,
      "local": offline,
    }
  }
  guard confirm == Some(token) else { return fallback("not_confirmed") }
  guard !key.trim().is_empty() && !key.contains_any(chars="\r\n") else {
    return fallback("missing_key")
  }
  guard !model.trim().is_empty() &&
    !url.contains_any(chars="@?#\r\n\\ ") &&
    (url.has_prefix("https://") || url.has_prefix("http://127.0.0.1:")) else {
    return fallback("configuration")
  }
  let result = @async.with_timeout_opt(timeout, () => {
    send(url, key, body.stringify())
  }) catch {
    _ => return fallback("unavailable")
  }
  match result {
    Some(answer) => { "mode": "ai", "advice": answer, "local": offline }
    None => fallback("timeout")
  }
}
