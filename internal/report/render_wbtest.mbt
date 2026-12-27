///|
test "escape arbitrary labels, quote commas and guard spreadsheet formulas" {
  assert_eq(escape("<a&b>"), "&lt;a&amp;b&gt;")
  assert_eq(csv_cell("a,\"b"), "\"a,\"\"b\"")
  assert_eq(csv_cell(" =1"), "\"' =1\"")
  assert_eq(fraction(0, Some(0)), "0")
  assert_eq(fraction(2, None), "2")
  assert_eq(fraction(2, Some(5)), "2/5")
}
