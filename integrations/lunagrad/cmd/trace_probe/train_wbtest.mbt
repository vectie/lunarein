///|
test "single class cannot train a head, balanced labels can" {
  let a : Row = { features: [1.0, 0.5, 0.0, -1.0], event: false, }
  let b : Row = { features: [1.0, 0.5, 0.0, 1.0], event: true, }
  assert_true(fit([a, a]) is None && fit([]) is None)
  let model = fit([a, b])
  assert_true(
    metrics([a, b], model) is { "frozen_brier": Number(v, ..), .. } && v < 0.25,
  )
  assert_true(metrics([a], None) is { "evaluated": false, .. })
  assert_true(
    (Some(fit([{ ..a, features: [1.0], }])) catch { _ => None }) is None,
  )
}

///|
test "repacking a training panel does not create a holdout" {
  let x : Dataset = {
    schema: "lunarein.research-probe.v1",
    dataset: "different",
    panel: "shared",
    checks: 0,
    discoveries: [],
    regressions: [],
  }
  let m : Frozen = {
    schema: "lunarein.frozen-probe.v1",
    source: "first",
    panel: "shared",
    input: "fit",
    discovery: None,
    regression: None,
  }
  assert_true((Some(score(x, m, true)) catch { _ => None }) is None)
  assert_true(
    score({ ..x, panel: "unseen", }, m, true) is { "held_out": true, .. },
  )
}
