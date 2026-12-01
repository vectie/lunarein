///|
pub fn Candidate::tensor_vocabulary(self : Candidate) -> String {
  let width = self.state.parameters()[0].shape().dimensions()[0]
  "weight:F64:[\{width},\{width}]"
}

///|
/// Serialize the tiny pilot's one named tensor, not its optimizer state.
pub fn Candidate::artifact(self : Candidate) -> Bytes {
  let weight = self.state.parameters()[0]
  let width = weight.shape().dimensions()[0]
  let extent = weight.shape().size()
  let header = @utf8.encode(
    "{\"weight\":{\"dtype\":\"F64\",\"shape\":[\{width},\{width}],\"data_offsets\":[0,\{8 * extent}]}}",
  )
  let padding = (8 - header.length() % 8) % 8
  let data : Array[Byte] = []
  push_u64(data, (header.length() + padding).to_uint64())
  for byte in header {
    data.push(byte)
  }
  for _ in 0..<padding {
    data.push(b' ')
  }
  for value in weight.data() {
    push_u64(data, value.reinterpret_as_uint64())
  }
  Bytes::from_array(data)
}

///|
fn push_u64(out : Array[Byte], value : UInt64) -> Unit {
  for i in 0..<8 {
    out.push((value >> (i * 8)).to_byte())
  }
}

///|
#derive(ToJson, FromJson)
priv struct PublicationBinding {
  root : String
  artifact : String
  optimizer : String
  vocabulary : String
}

///|
pub struct PendingPublication {
  priv fs : @publication_fs.PublicationFs
  priv result : @trainer.TrainerStepResult
  artifact_path : String
  recovered : Bool
}

///|
pub fn PendingPublication::artifact_digest(
  self : PendingPublication,
) -> @identity.Sha256Digest {
  self.fs.manifest().artifact_digest()
}

///|
/// Recover previously issued identities without issuing them again.
pub async fn Candidate::resume_publication(
  self : Candidate,
) -> PendingPublication {
  let binding : PublicationBinding = @json.from_json(
    @json.parse(@fs.read_file(self.root + "/publication.json").text()),
  )
  self.begin_publication(
    root=binding.root,
    artifact_digest=@identity.Sha256Digest::parse(binding.artifact),
    optimizer_state_digest=@identity.Sha256Digest::parse(binding.optimizer),
    tensor_vocabulary_digest=@identity.Sha256Digest::parse(binding.vocabulary),
  )
}

///|
/// The existing publication authority supplies these identities. This adapter
/// does not calculate a new digest or bypass v1's byte verification.
pub async fn Candidate::begin_publication(
  self : Candidate,
  root~ : String,
  artifact_digest~ : @identity.Sha256Digest,
  optimizer_state_digest~ : @identity.Sha256Digest,
  tensor_vocabulary_digest~ : @identity.Sha256Digest,
) -> PendingPublication {
  let artifact = self.artifact()
  let parent = self.request.batch().policy()
  guard parent.sequence() < 18446744073709551615UL else {
    raise PublicationConflict
  }
  let target = @identity.PolicyGeneration::new(
    sequence=parent.sequence() + 1UL,
    actor=artifact_digest,
    parent_actor=Some(parent.actor()),
  )
  let candidate = @update.CandidatePolicy::new(
    parent~,
    target~,
    artifact_digest~,
    tensor_vocabulary_digest~,
  )
  let manifest = @publication.FullArtifactManifest::new(
    id=@publication.PublicationId::new(self.request.id().value()),
    candidate~,
    total_bytes=artifact.length().to_int64(),
    chunk_bytes=artifact.length(),
    maximum_chunk_bytes=262144,
    rollout_rank_count=1,
    maximum_artifact_bytes=262144L,
    maximum_chunks=1,
    maximum_rollout_ranks=1,
  )
  let evidence = @update.OptimizerStepEvidence::new(
    step_id=@update.OptimizerStepId::new(self.state.step.to_uint64()),
    batch=self.request.batch(),
    candidate~,
    optimizer_state_digest~,
    trained_token_count=self.request.batch().trainable_token_count(),
    mean_loss=self.record.mean_loss,
  )
  let result = @trainer.TrainerStepResult::new(
    request=self.request,
    evidence~,
    candidate~,
  )
  let binding : PublicationBinding = {
    root,
    artifact: artifact_digest.as_string(),
    optimizer: optimizer_state_digest.as_string(),
    vocabulary: tensor_vocabulary_digest.as_string(),
  }
  let text = ToJson::to_json(binding).stringify()
  let binding_path = self.root + "/publication.json"
  write_record(self.root, "publication.json", text) catch {
    err => {
      guard @fs.exists(binding_path) else { raise err }
      guard @fs.read_file(binding_path).text() == text else {
        raise PublicationConflict
      }
    }
  }
  let fs = @publication_fs.PublicationFs::open(root, manifest)
  errdefer (fs.close() catch { _ => () })
  let recovered = match fs.state() {
    AwaitingTransport => {
      fs.begin_transfer()
      // The artifact fits exactly one chunk, so the issued digest serves
      // both roles without an extra chunk digest computation.
      let evidence = @publication.ArtifactChunkEvidence::new(
        manifest~,
        index=0,
        chunk_digest=artifact_digest,
      )
      fs.write_chunk(evidence, artifact)
      fs.seal()
      false
    }
    AwaitingRecoveredRankAcknowledgements => true
    _ => raise PublicationConflict
  }
  let artifact_path = "\{root}/policy-\{target.sequence()}-\{artifact_digest.as_string()}/model.safetensors"
  { fs, result, artifact_path, recovered, }
}

///|
/// The v1 single-rank pilot commits only after the reader acknowledges the
/// exact candidate. Reopened sessions must obtain acknowledgement again.
pub fn PendingPublication::commit(
  self : PendingPublication,
  observed~ : @identity.Sha256Digest,
) -> (@trainer.TrainerStepResult, @publication.PublicationOwner) raise {
  self.fs.acknowledge_rank(0, observed)
  if self.fs.state() is ReadyToCommit {
    self.fs.commit()
  }
  (self.result, self.fs.committed_publication())
}

///|
pub fn PendingPublication::close(self : PendingPublication) -> Unit raise {
  self.fs.close()
}
