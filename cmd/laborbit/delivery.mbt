///|
async fn delivery_command(args : ArrayView[String]) -> (Int32, String) {
  match args {
    ["publish", session, archive, dir] => {
      let task = session_file(session).pin(@bundle.load(archive))
      let s = task.session
      let name = s.session_id +
        "@" +
        s.task_id +
        "@" +
        s.round.to_string() +
        ".task.json"
      let path = dir + "/" + name
      @disk.write_file(
        path,
        task.to_json().stringify(indent=2),
        create_mode=CreateNew,
      )
      (0, path)
    }
    ["claim", path, archive, device, root] => {
      let task = @lab.Delivery::parse(@fs.read_file_to_string(path))
      let reply = @workspace.claim(task, archive, device, root)
      (0, reply.stringify(indent=2))
    }
    ["deliveries", path, .. files] => {
      let task = @lab.Delivery::parse(@fs.read_file_to_string(path))
      let inputs = Map([])
      for file in files {
        inputs[file] = @fs.read_file_to_string(file) catch { _ => "" }
      }
      (0, task.summary(inputs).stringify(indent=2))
    }
    _ => (2, "Invalid delivery arguments. Run laborbit --help.")
  }
}
