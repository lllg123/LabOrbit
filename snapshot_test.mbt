///|
test "probe JSON preserves observations and imports as C03 inventory" {
  let snapshot = @laborbit.Snapshot::new(
    device_id="pc-1",
    room="A",
    seat="01",
    os="Windows",
    observed_at_ms=1234UL,
    moon=Available("0.1.2"),
    workspace=Directory,
  )
  let text = snapshot.export_json()
  let copy = @laborbit.Snapshot::parse(text)
  assert_eq(copy.export_json(), text)
  let stock = @laborbit.Inventory::new().with_snapshot(text)
  assert_true(stock.devices()[0].software[0].version == Some("0.1.2"))
}

///|
test "incomplete probes do not manufacture a version" {
  let failures : Array[@laborbit.MoonFact] = [
    Missing,
    TimedOut,
    Unparseable,
    Failed,
  ]
  for failure in failures {
    let item = @laborbit.Snapshot::new(
      device_id="pc",
      room="A",
      seat="02",
      os="Linux",
      observed_at_ms=20UL,
      moon=failure,
      workspace=Unknown,
    )
    let copy = @laborbit.Snapshot::parse(item.export_json())
    assert_eq(copy.moon.status(), failure.status())
    assert_eq(copy.workspace.status(), "unknown")
    assert_true(
      @laborbit.Inventory::new().with_snapshot(item.export_json()).devices()[0].software.is_empty(),
    )
  }
}

///|
test "plain inventory, contradictory version and unknown statuses are rejected" {
  let text = @laborbit.Snapshot::new(
    device_id="pc",
    room="A",
    seat="02",
    os="Linux",
    observed_at_ms=20UL,
    moon=Available("0.1.1"),
    workspace=Directory,
  ).export_json()
  let plain =
    #|[{"device_id":"pc","room":"A","seat":"02","os":"Linux","software":[]}]
  for
    invalid in [
      plain,
      "[]",
      text.replace(old="\"ok\"", new="\"missing\""),
      text.replace(old="directory", new="no-such-status"),
    ] {
    let rejected = try {
      ignore(@laborbit.Snapshot::parse(invalid))
      false
    } catch {
      @laborbit.InvalidInventory(_) => true
    }
    assert_true(rejected)
  }
}
