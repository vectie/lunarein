///|
#derive(FromJson)
priv struct Row {
  features : Array[Double]
  event : Bool
}

///|
#derive(FromJson)
priv struct Dataset {
  schema : String
  dataset : String
  panel : String
  checks : Int32
  discoveries : Array[Row]
  regressions : Array[Row]
}

///|
#derive(FromJson, ToJson)
priv struct Frozen {
  schema : String
  source : String
  panel : String
  input : String
  discovery : Array[Double]?
  regression : Array[Double]?
}

///|
fn validate(rows : Array[Row]) -> Unit raise {
  guard rows.length() <= 500 &&
    rows
    .iter()
    .all(r => {
      r.features.length() == 4 &&
      r.features[0] == 1.0 &&
      r.features.iter().all(v => v >= -3.0 && v <= 3.0)
    }) else {
    fail("Invalid feature matrix")
  }
}

///|
/// An offline feedback diagnostic. No updates to a language policy.
fn fit(rows : Array[Row]) -> Array[Double]? raise {
  validate(rows)
  let n = rows.length()
  let events = rows.filter(r => r.event).length()
  if events == 0 || events == n {
    return None
  }
  let input = @tensor.Shape::new([n, 4])
  let target = @tensor.Shape::new([n, 2])
  let weights = @tensor.Shape::new([4, 2])
  let b = @ir.Builder::new()
  let w = b.emit(Input(0, weights))
  let x = b.emit(Input(1, input))
  let y = b.emit(Input(2, target))
  let logits = b.emit(Matmul(x, w))
  let selected = b.emit(Mul(b.emit(LogSoftmax(logits, 1)), y))
  let per_row = b.emit(Sum(selected, 1))
  let total = b.emit(Reshape(b.emit(Sum(per_row, 0)), @tensor.Shape::scalar()))
  let objective = b.emit(Neg(b.emit(Div(total, b.scalar(n.to_double())))))
  let mut state = @optim.State::new(Sgd(learning_rate=0.25, weight_decay=0.0), [
    @tensor.Tensor::new(weights, Array::make(8, 0.0)),
  ])
  let job = @training.Trainer::prepare(
    b.freeze(),
    objective,
    [w],
    state.recipe,
    67108864L,
  )
  let values = []
  let labels = Array::make(n * 2, 0.0)
  for i, r in rows {
    values.append(r.features)
    labels[i * 2 + (if r.event { 1 } else { 0 })] = 1.0
  }
  let bindings = [
    (1, @tensor.Tensor::new(input, values)),
    (2, @tensor.Tensor::new(target, labels)),
  ]
  for _ in 0..<24 {
    state = job.step(state, bindings).state
  }
  Some(state.parameters()[0].data())
}

///|
fn metrics(rows : Array[Row], head : Array[Double]?) -> Json raise {
  validate(rows)
  let n = rows.length()
  let events = rows.filter(r => r.event).length()
  guard head is Some(w) && n > 0 else {
    return { "n": n, "events": events, "evaluated": false }
  }
  guard w.length() == 8 && w.iter().all(v => v >= -100.0 && v <= 100.0) else {
    fail("Invalid weights")
  }
  let mut brier = 0.0
  for r in rows {
    let mut logit = 0.0
    for j, v in r.features {
      logit += v * (w[j * 2 + 1] - w[j * 2])
    }
    let err = 1.0 / (1.0 + @math.exp(-logit)) -
      (if r.event { 1.0 } else { 0.0 })
    brier += err * err
  }
  {
    "n": n,
    "events": events,
    "evaluated": true,
    "zero_init_brier": 0.25,
    "frozen_brier": brier / n.to_double(),
  }
}
