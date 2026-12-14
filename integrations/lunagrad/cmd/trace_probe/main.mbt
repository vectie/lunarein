///|
async fn read_checked(file : String, digest : String) -> Json {
  guard @fs.file_size(file) <= 1048576L else { fail("Oversize probe") }
  let content = @fs.read_file(file)
  guard @publication_fs.sha256_bytes(content.binary()) ==
    @identity.Sha256Digest::parse(digest) else {
    fail("Changed evidence")
  }
  @json.parse(content.text(), reject_duplicate_keys=true)
}

///|
fn score(dataset : Dataset, model : Frozen, held_out : Bool) -> Json raise {
  guard model.schema == "lunarein.frozen-probe.v1" &&
    (
      !held_out ||
      (model.source != dataset.dataset && model.panel != dataset.panel)
    ) else {
    fail("Expected a separate evaluation archive and panel")
  }
  {
    "dataset": dataset.dataset,
    "held_out": held_out,
    "checks": dataset.checks,
    "training_input": model.input,
    "discovery": metrics(dataset.discoveries, model.discovery),
    "regression": metrics(dataset.regressions, model.regression),
  }
}

///|
async fn main {
  guard @env.args() is [_, action, file, digest, checkpoint, .. rest] else {
    fail("trace_probe fit|evaluate DATA SHA CHECKPOINT [CHECKPOINT_SHA]")
  }
  let data : Dataset = @json.from_json(read_checked(file, digest))
  guard data.schema == "lunarein.research-probe.v1" &&
    data.regressions.length() <= data.checks &&
    data.checks <= 500 else {
    fail("Invalid probe")
  }
  ignore(@identity.Sha256Digest::parse(data.dataset))
  ignore(@identity.Sha256Digest::parse(data.panel))
  match (action, rest) {
    ("fit", []) => {
      let frozen : Frozen = {
        schema: "lunarein.frozen-probe.v1",
        source: data.dataset,
        input: digest,
        panel: data.panel,
        discovery: fit(data.discoveries),
        regression: fit(data.regressions),
      }
      let report = score(data, frozen, false)
      let text = ToJson::to_json(frozen).stringify()
      let hash = @publication_fs.sha256_bytes(@utf8.encode(text)).as_string()
      @fs.write_file(checkpoint, text, create_mode=CreateNew, permission=0o600)
      let result : Json = { "checkpoint": hash, "training": report }
      println(result.stringify())
    }
    ("evaluate", [hash]) => {
      let model : Frozen = @json.from_json(read_checked(checkpoint, hash))
      println(score(data, model, true).stringify())
    }
    _ => fail("Use fit with a new path or evaluate with a checkpoint digest")
  }
}
