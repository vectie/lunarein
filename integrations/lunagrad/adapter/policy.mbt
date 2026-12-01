///|
/// A bounded on-policy bigram model: weight[previous_token, current_token].
/// The pilot purposefully has no PPO, stale replay, or general LM claim.
priv struct MaskedBatch {
  examples : Array[PolicyRow]
  evidence : Array[TrajectoryRecord]
  count : Int32
}

///|
#derive(ToJson)
priv struct PolicyRow {
  previous : Int32
  token : Int32
  advantage : Double
  trainable : Bool
  model_logprob : Double?
  sampling_logprob : Double?
}

///|
#derive(ToJson)
priv struct TrajectoryRecord {
  rollout : UInt64
  group : UInt64
  prompt : Array[Int32]
  count : Int32
  terminal : String
}

///|
fn bind_batch(
  request : @trainer.TrainingRequest,
  trajectories : ArrayView[@trajectory.Trajectory],
  vocab : Int32,
) -> MaskedBatch raise {
  let batch = request.batch()
  guard vocab >= 2 && vocab <= 128 &&
    batch.total_token_count() <= 256 &&
    trajectories.length() == batch.item_count() else {
    raise InvalidBinding
  }
  let examples : Array[PolicyRow] = []
  let evidence : Array[TrajectoryRecord] = []
  let mut count = 0
  for i, trajectory in trajectories {
    let item = batch.item_at(i)
    guard item.trajectory_identity().matches_trajectory(trajectory) &&
      item.source_policy() == batch.policy() &&
      trajectory.policy() == batch.policy() &&
      !item.has_value_returns() &&
      trajectory.prompt_length() > 0 && trajectory.prompt_length() <= 256 &&
      (trajectory.terminal() is (Completed | Truncated)) else {
      raise InvalidBinding
    }
    let prompt : Array[Int32] = []
    for j in 0..<trajectory.prompt_length() {
      let token = trajectory.prompt_token_at(j)
      guard token >= 0 && token < vocab else { raise InvalidBinding }
      prompt.push(token)
    }
    evidence.push({
      rollout: trajectory.rollout_id().value(),
      group: trajectory.group_id().value(),
      prompt,
      count: item.token_count(),
      terminal: if trajectory.terminal() is Completed { "completed" } else { "truncated" },
    })
    let mut previous = prompt[prompt.length() - 1]
    for j in 0..<item.token_count() {
      let token = trajectory.response_token_at(j)
      let id = token.token_id()
      guard id >= 0 && id < vocab else { raise InvalidBinding }
      let trainable = token.is_trainable()
      if trainable { count += 1 }
      examples.push({
        previous,
        token: id,
        advantage: item.target_value_at(j),
        trainable,
        model_logprob: token.model_logprob(),
        sampling_logprob: token.sampling_logprob(),
      })
      previous = id
    }
  }
  guard count > 0 && count == batch.trainable_token_count() else {
    raise InvalidBinding
  }
  { examples, evidence, count }
}

///|
fn run_step(
  batch : MaskedBatch,
  initial : @optim.State,
  vocab : Int32,
  backend : Backend,
) -> (@optim.State, Double, Double) raise {
  let rows = batch.examples.length()
  let shape = @tensor.Shape::new([rows, vocab])
  let b = @ir.Builder::new()
  let weight = b.emit(Input(0, @tensor.Shape::new([vocab, vocab])))
  let context = b.emit(Input(1, shape))
  let coefficients = b.emit(Input(2, shape))
  let logits = b.emit(Matmul(context, weight))
  let log_probs = b.emit(LogSoftmax(logits, 1))
  let selected = b.emit(Mul(log_probs, coefficients))
  let per_row = b.emit(Sum(selected, 1))
  let total = b.emit(Reshape(b.emit(Sum(per_row, 0)), @tensor.Shape::scalar()))
  let loss = b.emit(Neg(b.emit(Div(total, b.scalar(batch.count.to_double())))))
  let prepared = @training.Trainer::prepare(
    b.freeze(), loss, [weight], initial.recipe, 67108864L,
  )
  let inputs = Array::make(rows * vocab, 0.0)
  let targets = Array::make(rows * vocab, 0.0)
  for i, row in batch.examples {
    inputs[i * vocab + row.previous] = 1.0
    if row.trainable { targets[i * vocab + row.token] = row.advantage }
  }
  let bindings = [
    (1, @tensor.Tensor::new(shape, inputs)),
    (2, @tensor.Tensor::new(shape, targets)),
  ]
  match backend {
    Cpu => {
      let step = prepared.step(initial, bindings)
      (step.state, step.loss, step.gradient_norm)
    }
    Cuda(artifact~, ordinal~) => {
      let owner = prepared.open_cuda_resident(initial, artifact, ordinal, 67108864L)
      errdefer (owner.close() catch { _ => () })
      let metrics = owner.step(bindings)
      let snapshot = owner.snapshot()
      owner.close()
      (snapshot, metrics.loss, metrics.gradient_norm)
    }
  }
}
