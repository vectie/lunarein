///|
priv struct Fixture {
  parent : @identity.PolicyGeneration
  request : @trainer.TrainingRequest
  trajectory : @trajectory.Trajectory
  initial : @optim.State
}

///|
fn fixture(changed : Bool) -> Fixture raise {
  let parent = @identity.PolicyGeneration::initial(
    @identity.Sha256Digest::parse(
      "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    ),
  )
  let trajectory = @trajectory.Trajectory::new(
    rollout_id=@identity.RolloutId::new(1UL),
    group_id=@identity.GroupId::new(1UL),
    policy=parent,
    prompt_tokens=[0],
    response_tokens=[
      @trajectory.RolloutToken::model(
        token_id=1, model_logprob=-1.3862943611198906,
        sampling_logprob=-0.9, maximum_token_id=3,
      ),
      @trajectory.RolloutToken::environment(token_id=2, maximum_token_id=3),
      @trajectory.RolloutToken::model(
        token_id=3, model_logprob=-1.3862943611198906,
        sampling_logprob=-0.8, maximum_token_id=3,
      ),
    ],
    terminal=Completed,
    maximum_prompt_tokens=16,
    maximum_response_tokens=16,
    maximum_token_id=3,
  )
  let item = @update.TrainingItemRef::new(
    trajectory=trajectory.evidence_identity(),
    target_values=[if changed { 1.5 } else { 1.0 }, 0.0, 2.0],
  )
  let batch = @update.TrainingBatch::new(
    id=@update.TrainingBatchId::new(7UL),
    policy=parent,
    items=[item],
    maximum_items=1,
    maximum_total_tokens=16,
    maximum_trainable_tokens=16,
  )
  let request = @trainer.TrainingRequest::new(
    id=@trainer.TrainingRequestId::new(11UL), batch~,
  )
  let initial = @optim.State::new(
    AdamW(
      learning_rate=0.01, beta1=0.9, beta2=0.999, epsilon=1.0e-8,
      weight_decay=0.0,
    ),
    [@tensor.Tensor::full(@tensor.Shape::new([4, 4]), 0.0)],
    parameter_slots=[0],
  )
  { parent, request, trajectory, initial }
}

///|
fn near(actual : Double, expected : Double) -> Unit raise {
  guard (actual - expected).abs() < 1.0e-12 else {
    fail("oracle differs: actual=\{actual} expected=\{expected}")
  }
}

///|
fn verify_update(candidate : @adapter.Candidate) -> Unit raise {
  let next = @checkpoint.decode(candidate.checkpoint())
  assert_eq(next.step, 1)
  near(candidate.mean_loss(), 2.0794415416798357)
  near(candidate.gradient_norm(), 0.9682458365518543)
  for row in 0..<4 {
    for col in 0..<4 {
      let g = match (row, col) {
        (0, 1) => -0.375
        (0, _) => 0.125
        (2, 3) => -0.75
        (2, _) => 0.25
        _ => 0.0
      }
      let i = row * 4 + col
      near(next.parameters()[0].at(i), -0.01 * g / (g.abs() + 1.0e-8))
      near(next.first_moments()[0].at(i), 0.1 * g)
      near(next.second_moments()[0].at(i), 0.001 * g * g)
      if row == 1 {
        assert_eq(next.parameters()[0].at(i), 0.0)
        assert_eq(next.first_moments()[0].at(i), 0.0)
        assert_eq(next.second_moments()[0].at(i), 0.0)
      }
    }
  }
}
