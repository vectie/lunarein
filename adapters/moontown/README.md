# MoonTown research evidence

Run from LunaRein with an operator-reviewed MoonTown archive and the approved digest from a separate review step.

```sh
moon run adapters/moontown -- "$ARCHIVE" "$REVIEWED_SHA256" "$NEW_PROMPTS"
```

The importer accepts `moontown.research-candidates.v1` for the planned Qwen4-35B-A3B experiment. It checks up to 500 examples in a 32 MB archive, verifies the byte digest, rejects reused request and Book receipts, checks pooled findings against paired outcomes and verifies signed method checks against the same participant's comparable history. MoonTown owns novelty across panels. Record an exploration reward once per new finding. MoonProj owns regressions. An omitted reading has no check.

Each line of the exclusive, owner-only output carries schema `lunarein.resample-prompt.v1`, dataset digest, target, local ID and pre-outcome prompt. Use the digest and ID together. Keep original archives private. Prompts include authorized shared text and may contain identifiers. Never put either file into ordinary logs or source control.

Historical answers are evidence for review. Before generating a policy trajectory, pin the actual actor and tokenizer, sample from that actor, record token origins and both logprob streams, then score its own results. The importer schedules no accelerators and publishes no policy.

## Check the feedback before training a policy

Use `--probe` after the output path to produce a private, digest-bound numerical file for the [LunaGrad diagnostic](../../integrations/lunagrad/README.mbt.md). The same validation runs for both exports. Keep the printed digest separate.

```sh
moon run adapters/moontown -- "$ARCHIVE" "$REVIEWED_SHA256" "$FEATURES" --probe
```

Each discovery row represents one distinct intervention, set of fixed factors and metric. Its features are a constant, the first proposed pair count divided by 64, the number of fixed factors divided by four and the signed forecast divided by 100. Later observations can affect the event label only. Count a new supported finding once, exclude known replications and treat the rest as no award observed. Lack of an award says nothing about the quality of a prediction or the profit of a strategy.

A check enters the independent method rows only with a prior successful baseline. Inputs are a constant, the referenced pair count divided by 64 and its two observed rates. The event is the validated MoonProj regression. No participant, prompt, free-text answer, current measurement counts or gateway identifiers are exported as features. Keep numerical files private too.
