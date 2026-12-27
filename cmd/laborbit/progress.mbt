///|
fn progress_command(args : ArrayView[String]) -> (Int32, String) raise {
  let value = match args {
    ["event", file, exercise, student, seat, kind] =>
      session_file(file).event(exercise, student, seat, kind)
    ["progress", file, exercise, roster, .. paths] => {
      let names = if roster == "-" {
        None
      } else {
        Some(@fs.read_file_to_string(roster))
      }
      let sources = []
      for path in paths {
        sources.push(@fs.read_file_to_string(path))
      }
      session_file(file).progress(exercise, names, sources)
    }
    _ => return (2, "Invalid learning arguments. Run laborbit --help.")
  }
  (0, value.stringify(indent=2))
}
