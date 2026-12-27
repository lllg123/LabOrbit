///|
fn sample() -> String {
  let text =
    #|{"device_id":"alice","raw_log":"C:/secret","checks":[{"key":"moon.version","expected":"0.1.1","actual":"private","reason":"moon_timeout","status":"unknown"}]}
  text
}

///|
async test "preview, denied, modified and unconfigured requests do not send" {
  let mut calls = 0
  let send : async (String, String, String) -> String = (_, _, _) => {
    calls += 1
    "ok"
  }
  let url = "https://example.invalid/test"
  let preview = tutor(sample(), url, "demo", "key", None, send~)
  guard preview is { "confirm": String(token), "body": body, .. } else {
    fail("preview missing")
  }
  for value in ["alice", "secret", "private", "raw_log"] {
    assert_false(body.stringify().contains(value))
  }
  ignore(tutor(sample(), url, "demo", "key", Some("no"), send~))
  ignore(tutor(sample(), url, "other", "key", Some(token), send~))
  assert_true(
    tutor(sample(), url, "demo", "", Some(token), send~)
    is { "reason": "missing_key", .. },
  )
  assert_eq(calls, 0)
  let slow = tutor(sample(), url, "demo", "key", Some(token), timeout=10, send=(
    _,
    _,
    _,
  ) => {
    @async.sleep(500)
    "late"
  })
  assert_true(
    slow
    is {
      "mode": "offline",
      "reason": "timeout",
      "local": { "guidance": [_, ..], .. },
      ..
    },
  )
}

///|
async test "loopback provider receives exactly the preview body" {
  @async.with_task_group() <| group => {
    let server = @http.Server(@socket.Addr::parse("127.0.0.1:0"))
    group.add_defer(() => server.close())
    let url = "http://127.0.0.1:\{server.addr.port()}/chat"
    let preview = tutor(sample(), url, "test", "dummy", None)
    guard preview is { "confirm": String(token), "body": body, .. } else {
      fail("missing preview")
    }
    let mut sent = ""
    group.spawn_bg(no_wait=true) <| () => {
      server.run_forever() <| ((req, reader, conn) => {
        assert_eq(req.path, "/chat")
        sent = reader.read_all().text()
        conn.send_response(200, "OK")
        conn.write(
          "{\"choices\":[{\"message\":{\"content\":\"display only\"}}]}",
        )
        conn.end_response()
      })
    }
    let result = tutor(
      sample(),
      url,
      "test",
      "dummy",
      Some(token),
      timeout=3000,
    )
    assert_eq(sent, body.stringify())
    assert_true(result is { "mode": "ai", "advice": "display only", .. })
  }
}
