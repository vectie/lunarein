///|
#derive(Debug, Eq)
pub(all) suberror AdapterError {
  InvalidBinding
  RequestConflict
  UnresolvedClaim
  InvalidCandidate
  PublicationConflict
}

///|
#derive(ToJson)
pub(all) enum Backend {
  Cpu
  Cuda(artifact~ : String, ordinal~ : Int32)
}

///|
#derive(ToJson)
priv struct Claim {
  schema : Int32
  request : UInt64
  batch : UInt64
  parent : String
  parent_sequence : UInt64
  parent_previous : String?
  original : String
  vocab : Int32
  backend : Backend
  trajectories : Array[TrajectoryRecord]
  rows : Array[PolicyRow]
}

///|
#derive(ToJson, FromJson)
priv struct StoredCandidate {
  schema : Int32
  checkpoint : String
  mean_loss : Double
  gradient_norm : Double
}

///|
pub struct Candidate {
  priv root : String
  priv request : @trainer.TrainingRequest
  priv record : StoredCandidate
  priv state : @optim.State
  computed : Bool
}

///|
async fn write_record(root : String, filename : String, text : String) -> Unit {
  @fs.write_file(
    root + "/" + filename, text, create_mode=CreateNew, permission=0o600,
    sync=Full,
  )
  let directory = @fs.open(root, mode=ReadOnly)
  defer directory.close()
  directory.sync()
}

///|
/// The caller retains one stable journal directory per pending request. A
/// process interruption after claim but before result is intentionally not
/// automatically retried. An interrupted partial record also fails closed.
pub async fn prepare(
  root~ : String,
  request~ : @trainer.TrainingRequest,
  trajectories~ : ArrayView[@trajectory.Trajectory],
  parent~ : @identity.PolicyGeneration,
  initial~ : @optim.State,
  vocab~ : Int32,
  backend~ : Backend,
) -> Candidate {
  guard request.batch().policy() == parent &&
    vocab >= 2 && vocab <= 128 &&
    initial.parameter_slots() == [0] &&
    initial.step < 2147483647 &&
    initial.parameters()[0].shape() == @tensor.Shape::new([vocab, vocab]) else {
    raise InvalidBinding
  }
  let batch = bind_batch(request, trajectories, vocab)
  let claim : Claim = {
    schema: 1,
    request: request.id().value(),
    batch: request.batch().id().value(),
    parent: parent.actor().as_string(),
    parent_sequence: parent.sequence(),
    parent_previous: parent.parent_actor().map(d => d.as_string()),
    original: @checkpoint.encode(initial),
    vocab,
    backend,
    trajectories: batch.evidence,
    rows: batch.examples,
  }
  let claim_path = root + "/claim.json"
  let result_path = root + "/candidate.json"
  let key = ToJson::to_json(claim).stringify()
  let acquired = {
    write_record(root, "claim.json", key)
    true
  } catch {
    err => if @fs.exists(claim_path) { false } else { raise err }
  }
  let record = if acquired {
    let (state, mean_loss, gradient_norm) = run_step(batch, initial, vocab, backend)
    let record : StoredCandidate = {
      schema: 1,
      checkpoint: @checkpoint.encode(state),
      mean_loss,
      gradient_norm,
    }
    write_record(root, "candidate.json", ToJson::to_json(record).stringify())
    record
  } else {
    guard @fs.read_file(claim_path).text() == key else { raise RequestConflict }
    guard @fs.exists(result_path) else { raise UnresolvedClaim }
    @json.from_json(@json.parse(@fs.read_file(result_path).text()))
  }
  let state = @checkpoint.decode(record.checkpoint)
  guard record.schema == 1 && state.step == initial.step + 1 &&
    state.parameter_slots() == initial.parameter_slots() &&
    state.parameters()[0].shape() == initial.parameters()[0].shape() &&
    state.recipe == initial.recipe && state.rng_state == initial.rng_state &&
    !record.mean_loss.is_nan() && !record.mean_loss.is_inf() &&
    record.gradient_norm >= 0.0 && !record.gradient_norm.is_inf() else {
    raise InvalidCandidate
  }
  { root, request, record, state, computed: acquired }
}

///|
pub fn Candidate::checkpoint(self : Candidate) -> String {
  self.record.checkpoint
}

///|
pub fn Candidate::mean_loss(self : Candidate) -> Double {
  self.record.mean_loss
}

///|
pub fn Candidate::gradient_norm(self : Candidate) -> Double {
  self.record.gradient_norm
}
