///|
fn escape(s : String) -> String {
  s
  .replace_all(old="&", new="&amp;")
  .replace_all(old="<", new="&lt;")
  .replace_all(old=">", new="&gt;")
  .replace_all(old="\"", new="&quot;")
}

///|
fn csv_cell(s : String) -> String {
  let protect = ["=", "+", "-", "@"].any(ch => s.trim().has_prefix(ch))
  let text = if protect { "'" + s } else { s }
  "\"" + text.replace_all(old="\"", new="\"\"") + "\""
}

///|
fn label(status : String) -> String {
  match status {
    "pass" => "就绪"
    "fail" => "异常"
    "unknown" => "待核实"
    _ => "未回报"
  }
}

///|
fn mark(value : Bool) -> String {
  if value {
    "是"
  } else {
    "否"
  }
}

///|
fn fraction(n : Int32, total : Int32?) -> String {
  match total {
    Some(t) if t > 0 => "\{n}/\{t}"
    _ => n.to_string()
  }
}

///|
fn metrics(r : @lab.ClassReport) -> Array[(String, Int32, Int32?)] {
  let total = Some(r.seats.length())
  [
    ("设备就绪", r.seats.filter(s => s.status == "pass").length(), total),
    ("未回报", r.seats.filter(s => s.status == "unreported").length(), total),
    ("已开始", r.started, r.total),
    ("验证通过", r.verified, r.total),
    ("已完成", r.completed, r.total),
  ]
}

///|
pub fn csv(r : @lab.ClassReport) -> String {
  let rows = []
  let s = r.session
  let prefix = [
      s.template.course_id,
      s.session_id,
      s.room,
      s.task_id,
      s.round.to_string(),
      r.exercise,
    ]
    .map(csv_cell)
    .join(",")
  let push = fn(cells : Array[String]) {
    rows.push(prefix + "," + cells.map(csv_cell).join(","))
  }
  rows.push(
    [
      "课程", "课次", "机房", "任务", "轮次", "练习", "类别", "项目",
      "数量", "总数", "设备或学习编号", "状态", "原因码", "当前座位",
      "累计座位", "当前设备数", "累计设备数", "开始", "验证通过",
      "完成",
    ]
    .map(csv_cell)
    .join(","),
  )
  for metric in metrics(r) {
    let (name, n, t) = metric
    push([
      "概览",
      name,
      n.to_string(),
      match t {
        Some(x) => x.to_string()
        None => ""
      },
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
      "",
    ])
  }
  for seat in r.seats {
    push([
      "设备",
      seat.seat,
      "",
      "",
      seat.device_id,
      label(seat.status),
      seat.reasons.join(" | "),
      "",
      "",
      "",
      "",
      "",
      "",
      "",
    ])
  }
  for learner in r.learners {
    let stage = if learner.completed {
      "已完成"
    } else if learner.verified {
      "验证通过"
    } else if learner.started {
      "已开始"
    } else {
      "未开始"
    }
    push([
      "练习",
      r.exercise,
      "",
      "",
      learner.student_id,
      stage,
      "",
      "",
      "",
      "",
      "",
      mark(learner.started),
      mark(learner.verified),
      mark(learner.completed),
    ])
  }
  for issue in r.issues {
    push([
      "问题",
      "当前及累计",
      "",
      "",
      "",
      "",
      issue.code,
      issue.current.join(" | "),
      issue.cumulative.join(" | "),
      issue.current.length().to_string(),
      issue.cumulative.length().to_string(),
      "",
      "",
      "",
    ])
  }
  "\u{FEFF}" + rows.join("\n")
}

///|
fn table(
  title : String,
  headers : Array[String],
  rows : Array[Array[String]],
) -> String {
  let html = StringBuilder()
  html.write_string("<section><h2>" + title + "</h2><table><thead><tr>")
  for header in headers {
    html.write_string("<th>" + header + "</th>")
  }
  html.write_string("</tr></thead><tbody>")
  if rows.is_empty() {
    html.write_string("<tr><td colspan=\"4\">暂无记录</td></tr>")
  }
  for row in rows {
    html.write_string("<tr>")
    for cell in row {
      html.write_string(
        "<td>" + escape(if cell.is_empty() { "—" } else { cell }) + "</td>",
      )
    }
    html.write_string("</tr>")
  }
  html.write_string("</tbody></table></section>")
  html.to_string()
}

///|
pub fn html(r : @lab.ClassReport) -> String {
  let head =
    #|<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    #|<title>LabOrbit · 实验课报告</title><style>
    #|*{box-sizing:border-box}body{margin:auto;padding:32px 4%;max-width:1220px;background:#f3f6fa;color:#172e48;font:15px/1.55 "Microsoft YaHei",sans-serif}
    #|header{background:#143047;color:white;padding:26px 30px;border-radius:16px}b{color:#70e0cd;letter-spacing:1px}h1{font-size:26px;margin:8px 0}
    #|main,aside{display:grid;gap:15px;margin:18px 0;grid-template-columns:repeat(2,minmax(0,1fr))}aside{grid-template-columns:repeat(5,1fr)}
    #|article,section{background:white;border:1px solid #dce4ec;border-radius:14px;padding:18px;overflow:auto}strong{display:block;font-size:28px;color:#007468;font-variant-numeric:tabular-nums}
    #|h2{margin:0 0 14px;font-size:18px}table{width:100%;border-collapse:collapse;text-align:left}th,td{padding:9px;border-bottom:1px solid #e3e9ef;overflow-wrap:anywhere}th{background:#edf3f6;color:#36536b;white-space:nowrap}
    #|td:first-child{font-weight:bold}footer{color:#4e657c;margin-top:16px}header{overflow-wrap:anywhere}@media(max-width:850px){main{display:block}section{margin-bottom:12px}aside{grid-template-columns:repeat(2,1fr)}}
    #|@media print{body{padding:0;background:white}header{color:#17344a;background:white}section{overflow:visible}tr{break-inside:avoid}}</style><body><header><b>LabOrbit　/　实验课报告</b>
  let s = r.session
  let out = StringBuilder()
  out.write_string(head)
  out.write_string(
    "<h1>" + escape(s.template.course_id + " · " + r.exercise) + "</h1>",
  )
  out.write_string(
    escape(
      s.room +
      " 机房　课次 " +
      s.session_id +
      "　任务 " +
      s.task_id +
      "　第 " +
      s.round.to_string() +
      " 轮",
    ) +
    "</header><aside>",
  )
  for metric in metrics(r) {
    let (title, n, t) = metric
    out.write_string(
      "<article>" + title + "<strong>" + fraction(n, t) + "</strong></article>",
    )
  }
  out.write_string("</aside><main>")
  out.write_string(
    table(
      "机房座位",
      ["座位", "设备", "状态", "原因码"],
      r.seats.map(s => {
        [s.seat, s.device_id, label(s.status), s.reasons.join("、")]
      }),
    ),
  )
  out.write_string(
    table(
      "练习检查点",
      ["匿名编号", "开始", "验证通过", "完成"],
      r.learners.map(v => {
        [v.student_id, mark(v.started), mark(v.verified), mark(v.completed)]
      }),
    ),
  )
  out.write_string("</main>")
  out.write_string(
    table(
      "共性问题 · 按设备去重",
      [
        "原因码", "当前设备", "本课累计", "当前座位 / 累计座位",
      ],
      r.issues.map(v => {
        [
          v.code,
          v.current.length().to_string(),
          v.cumulative.length().to_string(),
          (if v.current.is_empty() { "—" } else { v.current.join("、") }) +
          " / " +
          v.cumulative.join("、"),
        ]
      }),
    ),
  )
  let note = match r.total {
    None => "未提供学习名单，仅显示人数。"
    Some(0) => "学习名单为空。"
    _ => "练习按匿名编号计数。"
  }
  out.write_string(
    "<footer>" +
    note +
    "设备按本轮最新回执计数。本轮未采用 " +
    r.ignored.to_string() +
    " 份回执，损坏 " +
    r.damaged.to_string() +
    " 份。累计仅覆盖已导入记录。</footer></body></html>",
  )
  out.to_string()
}
