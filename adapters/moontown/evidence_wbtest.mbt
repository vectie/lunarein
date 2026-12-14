///|
fn fixture_digest(name : String) -> String {
  @publication_fs.sha256_bytes(@utf8.encode(name)).as_string()
}

///|
fn fixture_example(id : String, basis : String, answer : String) -> Example {
  let prediction : Json = {
    "basis": basis,
    "readback": answer,
    "factor": "1",
    "fixed_on": "",
    "metric": "2",
    "pairs": "16",
    "reasoning": "teacher-only",
    "target_pp": "10",
  }
  {
    id,
    participant: fixture_digest("local"),
    work: "circle-" + fixture_digest("work" + id),
    book_receipt: fixture_digest("book" + id),
    trace: {
      round: "22222222-2222-4222-8222-222222222222",
      request: "req-" + id,
      request_sha256: fixture_digest(id),
      latency_ms: 3,
    },
    prompt: "Predict the next observation",
    answer: prediction.stringify(),
    measurement: Some({
      ticket: fixture_digest("ticket" + id),
      pairs: 16,
      control: 2,
      variant: 9,
      split: [3, 0, 4, 0],
    }),
    check: None,
  }
}

///|
test "a previously correct signed reading is required for method loss" {
  let first = fixture_example("a", "-", "-")
  let correct : MethodCheck = {
    contract: "moonproj.delta-result.v1",
    ticket: fixture_digest("correct"),
    basis: "a",
    expected: 7,
    baseline: "",
    correct: true,
    loss: 0,
  }
  let second = { ..fixture_example("b", "a", "7"), check: Some(correct), }
  let prior = [first, second]
  let c = { ..correct, basis: "b", baseline: "a", correct: false, loss: 1, }
  let last = { ..fixture_example("c", "b", "-7"), check: Some(c), }
  validate_check(second, prior[:1])
  validate_check(last, prior[:])
  let probe = probe_inputs([first, second, last], [], "source", "panel")
  assert_true(
    probe is { "checks": 2, "regressions": [{ "event": true, .. }], .. },
  )
  let foreign = { ..last, participant: fixture_digest("foreign"), }
  assert_true(
    (Some(validate_check(foreign, prior[:])) catch { _ => None }) is None,
  )
  let unchecked = { ..last, check: None, }
  assert_true(
    (Some(validate_check(unchecked, prior[:])) catch { _ => None }) is None,
  )
}

///|
test "one pooled conclusion includes every replication" {
  let rows = [fixture_example("a", "-", "-"), fixture_example("b", "-", "-")]
  let finding : Finding = {
    replication: false,
    evidence: ["a", "b"],
    factor: 1,
    fixed_on: "",
    metric: 2,
    observation: "increase_observed",
    pairs: 32,
    delta: 14,
  }
  check_finding(finding, rows)
  let probe = probe_inputs(rows, [finding], "input", "panel")
  assert_true(
    probe
    is {
      "discoveries": [{ "event": true, .. }],
      "checks": 0,
      "regressions": [],
      ..
    },
  )
  assert_false(probe.stringify().contains("teacher-only"))
  let replay = probe_inputs(
    rows,
    [{ ..finding, replication: true, }],
    "input",
    "panel",
  )
  assert_true(replay is { "discoveries": [], .. })
  let omitted = { ..finding, evidence: ["a"], }
  assert_true((Some(check_finding(omitted, rows)) catch { _ => None }) is None)
}

///|
test "import pins archive bytes and separates the teacher answer from fresh prompts" {
  let e = fixture_example("a", "-", "-")
  let example : Json = {
    "id": e.id,
    "participant": e.participant,
    "work": e.work,
    "book_receipt": e.book_receipt,
    "trace": {
      "round": e.trace.round,
      "request": e.trace.request,
      "request_sha256": e.trace.request_sha256,
      "latency_ms": 3,
    },
    "prompt": e.prompt,
    "answer": e.answer,
  }
  fn archive(rows : Array[Json]) -> Bytes {
    let data : Json = {
      "schema": "moontown.research-candidates.v1",
      "target": "Qwen4-35B-A3B",
      "source_model": "moongate/teacher",
      "study": "study-" + fixture_digest("trial"),
      "panel": fixture_digest("panel"),
      "examples": rows,
      "conclusions": [],
    }
    @utf8.encode(data.stringify())
  }
  let bytes = archive([example])
  let hash = @publication_fs.sha256_bytes(bytes).as_string()
  let (lines, summary, _) = prepare(bytes, hash)
  assert_true(lines.contains(e.prompt))
  assert_false(
    lines.contains("teacher-only") || lines.contains(e.trace.request_sha256),
  )
  assert_true(summary is { "checks": 0, "policy_rollouts": 0, .. })
  let duplicate = archive([example, example])
  for digest in [hash, @publication_fs.sha256_bytes(duplicate).as_string()] {
    assert_true((Some(prepare(duplicate, digest)) catch { _ => None }) is None)
  }
}
