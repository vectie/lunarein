///|
/// Historical teacher observations. No actor generation or log probabilities
/// can be inferred here. Only the input is eligible for fresh sampling.
#derive(FromJson)
priv struct ResearchArchive {
  schema : String
  target : String
  source_model : String
  study : String
  panel : String
  examples : Array[Example]
  conclusions : Array[Finding]
}

///|
#derive(FromJson(fields(check(rename="method"))))
priv struct Example {
  id : String
  participant : String
  work : String
  book_receipt : String
  trace : Transport
  prompt : String
  answer : String
  measurement : PairResult?
  check : MethodCheck?
}

///|
#derive(FromJson)
priv struct Transport {
  round : String
  request : String
  request_sha256 : String
  latency_ms : Int32
}

///|
#derive(FromJson)
priv struct PairResult {
  ticket : String
  pairs : Int32
  control : Int32
  variant : Int32
  split : Array[Int32]
}

///|
#derive(FromJson)
priv struct MethodCheck {
  contract : String
  ticket : String
  basis : String
  baseline : String
  expected : Int32
  correct : Bool
  loss : Int32
}

///|
#derive(FromJson)
priv struct Prediction {
  basis : String
  readback : String
  factor : String
  fixed_on : String
  metric : String
  pairs : String
}

///|
#derive(FromJson)
priv struct Finding {
  replication : Bool
  evidence : Array[String]
  factor : Int32
  fixed_on : String
  metric : Int32
  observation : String
  pairs : Int32
  delta : Int32
}

///|
fn validate_check(example : Example, prior : ArrayView[Example]) -> Unit raise {
  let answer : Prediction = @json.from_json(@json.parse(example.answer))
  guard example.check is Some(c) else {
    guard answer.readback == "-" else { fail("Missing method evidence") }
    return
  }
  ignore(@identity.Sha256Digest::parse(c.ticket))
  guard c.contract == "moonproj.delta-result.v1" &&
    c.basis == answer.basis &&
    prior.iter().find_first(p => p.id == c.basis)
    is Some({ measurement: Some(m), .. }) &&
    c.expected == m.variant - m.control &&
    c.correct == (@string.parse_int(answer.readback) == c.expected) else {
    fail("Unmatched method evidence")
  }
  let mut baseline = ""
  for p in prior {
    guard p.participant == example.participant &&
      p.check is Some(prev) &&
      prior.iter().find_first(r => r.id == prev.basis)
      is Some({ measurement: Some(old), .. }) &&
      old.pairs == m.pairs else {
      continue
    }
    guard prev.basis != c.basis else { fail("Duplicate method evidence") }
    baseline = if prev.correct { prev.basis } else { "" }
  }
  let regression = !c.correct && !baseline.is_empty()
  guard c.baseline == baseline && c.loss == (if regression { 1 } else { 0 }) else {
    fail("Regression lacks a matching baseline")
  }
}

///|
fn check_finding(finding : Finding, examples : Array[Example]) -> Unit raise {
  let mut pairs = 0
  let mut left = 0
  let mut right = 0
  let mut delta = 0
  let ids = []
  for e in examples {
    guard e.measurement is Some(m) else { continue }
    let answer : Prediction = @json.from_json(@json.parse(e.answer))
    guard @string.parse_int(answer.factor) == finding.factor &&
      @string.parse_int(answer.metric) == finding.metric &&
      answer.fixed_on.length() == finding.fixed_on.length() &&
      answer.fixed_on.iter().all(c => finding.fixed_on.contains(c.to_string())) else {
      continue
    }
    ids.push(e.id)
    guard m.split is [a, b, c, d] else { fail("Missing split") }
    if finding.delta > 0 {
      guard b + d == 0 else { fail("Mixed evidence") }
    } else {
      guard a + c == 0 else { fail("Mixed evidence") }
    }
    pairs += m.pairs
    delta += m.variant - m.control
    left += a + b
    right += c + d
  }
  guard ids == finding.evidence &&
    pairs == finding.pairs &&
    pairs >= 16 &&
    left >= 2 &&
    right >= 2 &&
    left + right >= 6 &&
    delta == finding.delta &&
    finding.observation ==
    (if delta > 0 { "increase_observed" } else { "decrease_observed" }) else {
    fail("Unmatched pooled observation")
  }
}

///|
fn prepare(
  data : Bytes,
  approved : String,
) -> (String, Json, ResearchArchive) raise {
  guard @publication_fs.sha256_bytes(data) ==
    @identity.Sha256Digest::parse(approved) else {
    fail("Archive digest mismatch")
  }
  let archive : ResearchArchive = @json.from_json(
    @json.parse(@utf8.decode(data), reject_duplicate_keys=true),
  )
  let rows = archive.examples
  guard archive.schema == "moontown.research-candidates.v1" &&
    archive.target == "Qwen4-35B-A3B" &&
    archive.source_model.has_prefix("moongate/") &&
    archive.study.strip_prefix("study-") is Some(id) &&
    rows.length() is (1..<=500) &&
    archive.conclusions.length() <= rows.length() else {
    fail("Unsupported research archive")
  }
  ignore(@identity.Sha256Digest::parse(id.to_owned()))
  ignore(@identity.Sha256Digest::parse(archive.panel))
  let seen : Set[String] = Set([])
  let lines = StringBuilder()
  let mut checks = 0
  let mut loss = 0
  let mut reward = 0
  for i, e in rows {
    guard !e.prompt.trim().is_empty() &&
      e.work.strip_prefix("circle-") is Some(work) &&
      e.trace.round.length() == 36 &&
      e.trace.latency_ms >= 0 else {
      fail("Invalid trace")
    }
    for
      hash in [
        work.to_owned(),
        e.book_receipt,
        e.trace.request_sha256,
        e.participant,
      ] {
      ignore(@identity.Sha256Digest::parse(hash))
    }
    for key in [e.id, e.work, e.book_receipt, e.trace.round, e.trace.request] {
      guard !key.is_empty() && !seen.contains(key) else {
        fail("Reused receipt")
      }
      seen.insert(key)
    }
    if e.measurement is Some(m) {
      let p : Prediction = @json.from_json(@json.parse(e.answer))
      ignore(@identity.Sha256Digest::parse(m.ticket))
      guard !seen.contains(m.ticket) &&
        m.pairs is (1..<=64) &&
        m.pairs == @string.parse_int(p.pairs) &&
        m.control >= 0 &&
        m.variant >= 0 &&
        m.control <= m.pairs &&
        m.variant <= m.pairs &&
        m.split is [a, b, c, d] &&
        m.split.iter().all(n => n >= 0 && n <= m.pairs) &&
        a + b <= m.pairs / 2 &&
        c + d <= m.pairs - m.pairs / 2 &&
        a + c - b - d == m.variant - m.control &&
        m.control >= b + d &&
        m.control + a + c <= m.pairs else {
        fail("Invalid paired evidence")
      }
      seen.insert(m.ticket)
    }
    validate_check(e, rows[:i])
    if e.check is Some(c) {
      guard !seen.contains(c.ticket) else { fail("Reused method ticket") }
      seen.insert(c.ticket)
      checks += 1
      loss += c.loss
    }
    let record : Json = {
      "schema": "lunarein.resample-prompt.v1",
      "dataset": approved,
      "target": archive.target,
      "id": e.id,
      "prompt": e.prompt,
    }
    lines.write_string(record.stringify() + "\n")
  }
  let grouped : Set[String] = Set([])
  for finding in archive.conclusions {
    check_finding(finding, rows)
    for example_id in finding.evidence {
      guard !grouped.contains(example_id) else { fail("Duplicate reward") }
      grouped.insert(example_id)
    }
    if !finding.replication {
      reward += 1
    }
  }
  (
    lines.to_string(),
    {
      "dataset": approved,
      "target": archive.target,
      "prompts": rows.length(),
      "checks": checks,
      "loss": loss,
      "reward": reward,
      "replications": archive.conclusions.length() - reward,
      "policy_rollouts": 0,
    },
    archive,
  )
}
