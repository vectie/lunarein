///|
/// Collapse a pooled contrast to the first proposal. Later trials and
/// outcomes can change the label, never the features or the sample count.
fn probe_inputs(
  rows : Array[Example],
  conclusions : Array[Finding],
  dataset : String,
  panel : String,
) -> Json raise {
  let contrasts : Set[(Int32, Int32, Int32)] = Set([])
  let discoveries : Array[Json] = []
  let regressions : Array[Json] = []
  let mut checks = 0
  for row in rows {
    if row.check is Some(c) {
      checks += 1
      if !c.baseline.is_empty() {
        // Only previously successful tasks can regress. Both counts
        // belong to the previous result already visible to this agent.
        guard rows.iter().find_first(r => r.id == c.basis)
          is Some({ measurement: Some(m), .. }) else {
          fail("Missing check basis")
        }
        regressions.push({
          "features": [
            1.0,
            m.pairs.to_double() / 64.0,
            m.control.to_double() / m.pairs.to_double(),
            m.variant.to_double() / m.pairs.to_double(),
          ],
          "event": c.loss == 1,
        })
      }
    }
    guard row.measurement is Some(m) else { continue }
    let raw = @json.parse(row.answer, reject_duplicate_keys=true)
    guard raw is { "target_pp": String(delta), .. } else {
      fail("Missing prediction")
    }
    let p : Prediction = @json.from_json(raw)
    let factor = @string.parse_int(p.factor)
    let metric = @string.parse_int(p.metric)
    let size = @string.parse_int(delta)
    guard factor is (1..<=9) &&
      metric is (1..<=9) &&
      size >= -100 &&
      size <= 100 else {
      fail("Invalid contrast")
    }
    let mut bits = 0
    for c in p.fixed_on {
      let n = @string.parse_int(c.to_string())
      guard n is (1..<=9) && n != factor && (bits & (1 << n)) == 0 else {
        fail("Invalid fixed factor")
      }
      bits = bits | (1 << n)
    }
    let key = (factor, bits, metric)
    guard !contrasts.contains(key) else { continue }
    contrasts.insert(key)
    let finding = conclusions
      .iter()
      .find_first(f => f.evidence.contains(row.id))
    if finding is Some({ replication: true, .. }) {
      continue
    }
    discoveries.push({
      "features": [
        1.0,
        m.pairs.to_double() / 64.0,
        p.fixed_on.length().to_double() / 4.0,
        size.to_double() / 100.0,
      ],
      "event": finding is Some(_),
    })
  }
  {
    "schema": "lunarein.research-probe.v1",
    "dataset": dataset,
    "panel": panel,
    "checks": checks,
    "discoveries": discoveries,
    "regressions": regressions,
  }
}
