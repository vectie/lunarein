///|
async fn main {
  guard @env.args() is [_, root, action, .. mode] else {
    fail("usage: qualify ABSOLUTE_ROOT ACTION [ABSOLUTE_CUDA_ARTIFACT]")
  }
  let backend : @adapter.Backend = match mode {
    [] => Cpu
    [artifact] if artifact.has_prefix("/") => Cuda(artifact~, ordinal=0)
    _ => fail("invalid fixture backend")
  }
  let f = fixture(action == "conflict")
  let journal = root + "/journal"
  let candidate = @adapter.prepare(
    root=journal,
    request=f.request,
    trajectories=[f.trajectory],
    parent=f.parent,
    initial=f.initial,
    vocab=4,
    backend~,
  ) catch {
    @adapter.RequestConflict if action == "conflict" => {
      println("conflicting request rejected")
      return
    }
    @adapter.UnresolvedClaim if action == "unresolved" => {
      println("undecided claim blocked; no update")
      return
    }
    err => raise err
  }
  verify_update(candidate)
  assert_eq(candidate.computed, action == "prepare")
  println(
    "action=\{action} computed=\{candidate.computed} optimizer_step=1 masked_loss=\{candidate.mean_loss()}",
  )
  if action is ("prepare" | "resume") {
    return
  }
  guard action is ("seal" | "commit") else { fail("unexpected acceptance") }
  let artifact = candidate.artifact()
  // Fixture uses the existing publication authority. The adapter itself
  // accepts issued identities and adds no hashing implementation or scan.
  let pending = if action == "seal" {
    candidate.begin_publication(
      root=root + "/published",
      artifact_digest=@publication_fs.sha256_bytes(artifact),
      optimizer_state_digest=@publication_fs.sha256_bytes(
        @utf8.encode(candidate.checkpoint()),
      ),
      tensor_vocabulary_digest=@publication_fs.sha256_bytes(
        @utf8.encode(candidate.tensor_vocabulary()),
      ),
    )
  } else {
    candidate.resume_publication()
  }
  errdefer (pending.close() catch { _ => () })
  assert_eq(pending.recovered, action == "commit")
  let installed = @fs.read_file(pending.artifact_path).binary()
  guard installed == artifact else {
    fail("rollout reader received different weight bytes")
  }
  if action == "commit" {
    let transaction = @trainer.TrainerTransaction::new(f.request)
    transaction.dispatch()
    // Equality of installed bytes to the issued artifact is the local
    // rollout reader's evidence for acknowledging the issued digest.
    let digest = pending.artifact_digest()
    let (result, publication) = pending.commit(observed=digest)
    assert_eq(publication.state(), Committed)
    transaction.accept_result(result)
    transaction.complete()
    assert_eq(result.evidence().step_id().value(), 1UL)
    assert_eq(result.evidence().trained_token_count(), 2)
    assert_eq(result.candidate().target().sequence(), 2UL)
    println(
      "committed generation=2 artifact=\{digest.as_string()} reused=\{pending.recovered}",
    )
  } else {
    println("installed once; exiting before rank acknowledgement")
  }
  pending.close()
}
