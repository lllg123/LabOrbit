///|
fn initial() -> String {
  (
    #|[
    #|  {"device_id":"b","room":"B","seat":"01","os":"Linux","software":[]},
    #|  {"device_id":"a","room":"A","seat":"01","os":"Windows","software":[{"name":"moon"},{"name":"Git","version":null}]}
    #|]
  )
}

///|
fn rejected(stock : @laborbit.Inventory, source : String) -> String raise {
  ignore(stock.with_snapshot(source)) catch {
    @laborbit.InvalidInventory(reason) => return reason
  }
  fail("Expected inventory rejection")
}

///|
test "a seat label is local to a room, and order is independent of input" {
  let stock = @laborbit.Inventory::new().with_snapshot(initial())
  assert_eq(stock.devices().length(), 2)
  assert_eq(stock.devices()[0].device_id, "a")
  assert_eq(stock.devices(room="B")[0].os, "Linux")
  assert_true(stock.devices(room="absent").is_empty())
}

///|
test "omitted and null versions stay unknown through export and re-import" {
  let stock = @laborbit.Inventory::new().with_snapshot(initial())
  let devices = stock.devices()
  assert_true(devices[0].software[0].version is None)
  assert_true(devices[0].software[1].version is None)
  let exported = @json.to_json(devices).stringify()
  let copy = @laborbit.Inventory::new().with_snapshot(exported)
  assert_true(copy.devices() == devices)
}

///|
test "importing the same file twice or an empty batch is idempotent" {
  let stock = @laborbit.Inventory::new().with_snapshot(initial())
  let again = stock.with_snapshot(initial()).with_snapshot("[]")
  assert_true(stock.devices() == again.devices())
}

///|
test "replace a whole device, move it and preserve unrelated records" {
  let stock = @laborbit.Inventory::new().with_snapshot(initial())
  let update =
    #|[{"device_id":"a","room":"实验室","seat":"02","os":"Windows 11","software":[{"name":"moon","version":"v1"}]}]
  let next = stock.with_snapshot(update)
  assert_eq(next.devices().length(), 2)
  assert_true(next.devices(room="A").is_empty())
  let device = next.devices(room="实验室")[0]
  assert_eq(device.os, "Windows 11")
  assert_eq(device.software.length(), 1)
  assert_true(device.software[0].version == Some("v1"))
  assert_true(next.devices(room="B") == stock.devices(room="B"))
  assert_eq(stock.devices(room="A")[0].software.length(), 2)
}

///|
test "mutating a returned software list cannot change the saved inventory" {
  let stock = @laborbit.Inventory::new().with_snapshot(initial())
  stock.devices()[0].software.clear()
  assert_eq(stock.devices()[0].software.length(), 2)
}

///|
test "duplicate ids report both records even across rooms" {
  let source =
    #|[
    #|  {"device_id":"pc","room":"A","seat":"01","os":"Windows","software":[]},
    #|  {"device_id":"pc","room":"B","seat":"02","os":"Linux","software":[]}
    #|]
  let message = rejected(@laborbit.Inventory::new(), source)
  assert_true(message.contains("record 2.device_id"))
  assert_true(message.contains("record 1"))
}

///|
test "new seat collision reports room, seat, both rows and device ids" {
  let source =
    #|[
    #|  {"device_id":"a","room":"A","seat":"01","os":"Windows","software":[]},
    #|  {"device_id":"b","room":"A","seat":"01","os":"Linux","software":[]}
    #|]
  let message = rejected(@laborbit.Inventory::new(), source)
  assert_true(message.contains("A/01"))
  assert_true(message.contains("record 1 (a)"))
  assert_true(message.contains("record 2 (b)"))
}

///|
test "collision with an existing seat rejects the full update" {
  let stock = @laborbit.Inventory::new().with_snapshot(initial())
  let bad =
    #|[
    #|  {"device_id":"c","room":"C","seat":"02","os":"Linux","software":[]},
    #|  {"device_id":"b","room":"A","seat":"01","os":"Linux","software":[]}
    #|]
  let message = rejected(stock, bad)
  assert_true(message.contains("existing device a"))
  assert_true(message.contains("record 2 (b)"))
  assert_eq(stock.devices().length(), 2)
  assert_eq(stock.devices(room="B")[0].device_id, "b")
}

///|
test "two devices can swap seats in a single snapshot" {
  let stock = @laborbit.Inventory::new().with_snapshot(initial())
  let swap =
    #|[
    #|  {"device_id":"b","room":"A","seat":"01","os":"Linux","software":[]},
    #|  {"device_id":"a","room":"B","seat":"01","os":"Windows","software":[]}
    #|]
  let next = stock.with_snapshot(swap)
  assert_eq(next.devices(room="A")[0].device_id, "b")
  assert_eq(next.devices(room="B")[0].device_id, "a")
}

///|
test "reject malformed JSON, duplicate keys and missing fields" {
  let stock = @laborbit.Inventory::new()
  for source in ["[", "{}", "[{}]", "[{\"room\":\"A\",\"room\":\"B\"}]"] {
    assert_false(rejected(stock, source).is_empty())
  }
}

///|
test "invalid identifiers and software data retain the failing field" {
  let stock = @laborbit.Inventory::new()
  let blank =
    #|[{"device_id":"a","room":" ","seat":"01","os":"Linux","software":[]}]
  assert_true(rejected(stock, blank).contains("record 1.room"))
  let duplicate =
    #|[{"device_id":"a","room":"A","seat":"01","os":"Linux","software":[{"name":"moon"},{"name":"moon"}]}]
  assert_true(rejected(stock, duplicate).contains("software[1].name"))
  let wrong =
    #|[{"device_id":"a","room":"A","seat":"01","os":"Linux","software":[{"name":"moon","version":2}]}]
  assert_true(rejected(stock, wrong).contains("/software/0/version"))
}
