# MoonTown research evidence

Run from LunaRein with an operator-reviewed MoonTown archive and the approved digest from a separate review step.

```sh
moon run adapters/moontown -- "$ARCHIVE" "$REVIEWED_SHA256" "$NEW_PROMPTS"
```

The importer accepts `moontown.research-candidates.v1` for the planned Qwen4-35B-A3B experiment. It checks up to 500 examples in a 32 MB archive, verifies the byte digest, rejects reused request and Book receipts, checks pooled findings against paired outcomes and verifies signed method checks against the same participant's comparable history. MoonTown owns novelty across panels. Record an exploration reward once per new finding. MoonProj owns regressions. An omitted reading has no check.

Each line of the exclusive, owner-only output carries schema `lunarein.resample-prompt.v1`, dataset digest, target, local ID and pre-outcome prompt. Use the digest and ID together. Keep original archives private. Prompts include authorized shared text and may contain identifiers. Never put either file into ordinary logs or source control.

Historical answers are evidence for review. Before generating a policy trajectory, pin the actual actor and tokenizer, sample from that actor, record token origins and both logprob streams, then score its own results. The importer schedules no accelerators and publishes no policy.
