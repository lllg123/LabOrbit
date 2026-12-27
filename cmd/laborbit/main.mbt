///|
const HELP : String =
  #|LabOrbit - MoonBit classroom tools
  #|
  #|Usage: laborbit [--help]
  #|  -h, --help    Show this help

///|
fn run(args : ArrayView[String]) -> (Int32, String) {
  match args {
    [] | ["--help"] | ["-h"] => (0, HELP)
    _ => (2, "Invalid arguments. Run laborbit --help.")
  }
}

///|
fn main {
  let (code, message) = run(@env.args()[1:])
  println(message)
  if code != 0 {
    @env.exit(code)
  }
}
