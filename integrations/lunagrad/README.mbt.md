# LunaRein–LunaGrad trainer adapter

This optional native module depends on the public APIs of both projects.
Neither core depends on it. The bounded pilot accepts one v1 on-policy
training request for a tiny bigram policy. It supports a CPU reference or
explicit CUDA execution; it does not implement PPO, stale replay or Qwen.

The adapter matches the original trajectories, uses the preceding token as
context, and excludes environment tokens from the loss numerator and
denominator. The optimizer receives ordinary LunaGrad IR. The tensor
checkpoint is separate from the named FP64 safetensors serving artifact.

Use a stable, dedicated journal directory on a local filesystem. The
coordinator owns this directory and its exact parent checkpoint; it must
not replace records, create another journal for the same pending request,
or advance to the candidate before publication commits.

- `claim.json` is exclusively created and synchronized before running the
  optimizer. It binds the exact request, trajectories, backend and parent
  checkpoint without a digest.
- `candidate.json` durably records the resulting weights, moments, step,
  loss and norm. With the same claim, a restarted process reads this record
  instead of invoking the optimizer. A partial or claim-only journal fails
  closed; it does not authorize redispatch.
- `publication.json` binds the publisher and its issued identities before
  installation. The existing LunaRein filesystem publisher verifies and
  installs without overwrite. A restarted publisher reopens the same
  artifact and obtains the exact rank acknowledgement again. The adapter
  adds no hashing. Qualification uses the existing publication helper to
  issue the fixture identities.

The guarantee is **at most one optimizer dispatch per retained journal**,
not automatic progress after an interrupted in-flight step. Do not clear a
claim to retry. Loss of the journal or concurrent successor requests in
different journals is outside this pilot. Power-loss injection and
deployment transport are separate gates.

## Run the restart qualification

On the validation host, with sibling `lunarein` and `lunagrad` checkouts
and the same MoonBit 1.0 RC1 toolchain qualified by both projects:

The qualified LunaGrad revision is `d4e3c32390a6058f36ad36bfc75d3e6f8c4ddedd`.

```sh
cd lunarein/integrations/lunagrad
moon work init . ../.. ../../../lunagrad
moon check --target native --deny-warn --warn-list +73
moon build --target native --release --deny-warn --warn-list +73 cmd/qualify
moon run scripts/qualify.mbtx -- \
  "$PWD/_build/native/release/build/vectie/lunarein_lunagrad/cmd/qualify/qualify.exe" \
  /absolute/new/evidence-directory /absolute/lunagrad-cuda-artifact.so
```

Omit the last argument for the CPU reference. The CUDA artifact must match
the device; an artifact with cuBLAS also needs its library in the process
environment. The fixture compares all weights and both AdamW moment banks
against an analytic oracle. Separate processes exercise a duplicate request,
conflicting retry, restart after physical install and before acknowledgement,
retry after commit, and a claim-only restart.

## Qualification record

On 2 December 2026, the CUDA pilot on 192.168.2.191 under a 6 GiB host
limit and no unit swap produced loss `2.0794415416798357`, two trainable
tokens, and optimizer step 1. The analytic oracle matched every weight and
both moment banks. The publication root held exactly one candidate directory
for generation 2 after restart and a second commit request. Both recovery
processes reported `computed=false`; the candidate journal was byte-identical
throughout. A changed request and an unresolved claim were rejected.

Evidence: `/home/jiaanguo/Workspace/lunarein-mask-final-20261202` on .191.
LunaRein's 99 native tests and the source boundary check passed, as did
LunaGrad's 30 native tests with warning 73 enabled.
