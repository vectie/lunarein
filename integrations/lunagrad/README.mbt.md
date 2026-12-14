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

## Recorded SuperMimic world qualification

The optional `scripts/qualify_recorded_world.mbtx` applies the same
claim-before-dispatch convention to one independent recorded world update.
It is not the language-model trainer contract and requires neither token
trajectories nor policy publication. Use one dedicated local journal
directory per qualification and keep the executable, artifact, fixture
and reference at those immutable paths:

```sh
moon run --target native scripts/qualify_recorded_world.mbtx EXISTING_JOURNAL \
  ABSOLUTE_LUNAGRAD_EXECUTABLE ABSOLUTE_CUDA_ARTIFACT ABSOLUTE_REPLAY ABSOLUTE_REFERENCE \
  [DEVICE_RESERVE_BYTES]
```

The runner stores ordinary typed claim and receipt records; it does not
hash payloads, publish policies, or restart an unresolved CUDA dispatch.
The reference schema selects the staged Float64 path or the banked FP32
path. An explicit device reserve is accepted only on the banked path and
is part of that claim; it does not change node-level host admission.
On .191 the recorded 2,048-window world update passed from step 600 to
601. A second process reused the unchanged receipt without running the
optimizer; a changed executable and a claim-only restart were rejected.
The resident FP32 path separately passed the same update size and returned
`computed=false` at step 601 from a new process after its initial dispatch.
This is the qualification boundary for recorded world fitting, not a
replacement for live MoonRobo orchestration or full learner qualification.

For a multi-update recorded control, `scripts/plan_recorded_world.mbtx`
emits a no-overwrite plan with the exact sampled indices, outer iteration,
and cosine learning rate per draw. Run it with `NEW_ABSOLUTE_JSON START_STEP
FIRST_OUTER OUTER_COUNT SEED`. The staged replay excludes the final 128
archive rows and uses ten 2,048-window updates per outer iteration. The
same plan was consumed by LunaGrad CUDA and independent PyTorch through
step 620. The adapter does not collect simulation data, manage simulator
normalizers, or publish any policy, and is not imported by LunaRein core.

## Recorded SuperMimic actor qualification

`scripts/qualify_recorded_actor.mbtx` owns a separate, optional journal
for one 4,096-lane, 32-step recorded IEEE FP32 update. It reserves the
update before dispatching LunaGrad, uses the existing bounded CUDA runner,
then requires the independent numerical comparator to pass before writing
a receipt. The compiled model and its training process do not read numerical
reference outputs. This adapter never publishes a policy or treats a candidate
as a qualified live training run.

```sh
moon run --target native scripts/qualify_recorded_actor.mbtx -- \
  EXISTING_JOURNAL lunagrad-banked-recorded-actor-UNIQUE_RUN \
  ABSOLUTE_LUNAGRAD_ROOT ABSOLUTE_TRAINER ABSOLUTE_ARTIFACT \
  ABSOLUTE_ARCHIVE ABSOLUTE_RIG_ROOT ABSOLUTE_FP32_REFERENCE DEVICE_RESERVE_BYTES \
  [ABSOLUTE_PARENT_RUN]
```

Keep one dedicated journal and one set of immutable paths for the update.
On retry, a verified receipt is reused only if the same claim and a
complete candidate are present. A conflicting claim, or a claim without a
receipt, cannot dispatch another optimizer step. An interrupted operation
is not automatically replayed. This is an at-most-once guarantee per
retained journal; no payload hashing, simulator ownership, or dependency
from either core to the adapter is introduced.

Use a new journal for a descendant update. When `ABSOLUTE_PARENT_RUN` is
provided, the reference must name the same parent and the request binds
that path before dispatch; the returned candidate must record it too.
The original parent-free journals remain compatible.

On .191 the full 4,096-lane run passed the independent PyTorch FP32 loss,
pre-clip norm and three-bank checks at step 41. An in-flight duplicate
was rejected as unresolved, and a changed device reserve was rejected
as a claim conflict. A new process then returned `computed=false` and
`published=false` from the completed journal; the GPU worker journal
shows one start. Evidence: `lunarein-actor-fp32-20261202-v1.gpJu1UOA`
in `~/Workspace/lunagrad-smc-rollout-20261202-v1`. This validates receipt
recovery, not execution of the next optimizer step after checkpoint load.

## Recorded SuperMimic learner generation

The adjacent `scripts/record_supermimic_generation.mbtx` coordinates one
offline FP32 world→actor→critic generation without routing robot tensors
through the language-model protocol. LunaGrad owns tensor execution and
the world-to-rollout handoff; the adapter owns one claim, a matching
dispatch authorization, and one computation receipt. The receipt says `qualified=false`
and `published=false`. Numerical comparisons remain independent.

```text
moon run --target native scripts/record_supermimic_generation.mbtx -- EXISTING_JOURNAL UNIT LUNAGRAD EXECUTABLE ARTIFACT ARCHIVE RIG DEVICE_RESERVE_BYTES
```

On .191 the trained archive advanced world `600→601`, actor `40→41`, and
critic `800→820`. An in-flight duplicate and a conflicting device reserve
were rejected. A fresh process with the identical request returned
`computed=false`, without rerunning an optimizer. The separate numerical
gate passed for world and critic but failed for the actor, so no candidate
was approved or published. The `.191` journal is
`~/Workspace/lunagrad-smc-rollout-20261202-v1/lunarein-generation-fp32-20261202-v1.JwGUSsQz`.
No transport production integration, crash recovery for unresolved claims,
live simulator collection, or multi-generation learning is qualified.

An optional final `WORLD_PLAN` argument runs a complete **recorded** outer
iteration: ten ordered 2,048-window world updates from the archive's world
counter, then one actor update and the 20 critic minibatches. Generate a
single outer with `plan_recorded_world.mbtx ... OUTER_COUNT=1` (pass `1` in
the `OUTER_COUNT` position). The controller binds the literal plan and
retains a no-overwrite copy before dispatch. The worker consumes that copy,
uses its rate for all three optimizers and loads the final world checkpoint
for both actor and critic preparation. The receipt verifies each world counter,
the scheduled rate, and all three final banks. The legacy command still runs
one world update and keeps its existing journal format.

This path has the original outer-loop update ordering, but still consumes the
recorded replay, actor starts, normalizers, and critic permutations. It does
not connect the simulator, qualify the policy, or publish it.

The alternate `moonrobo.supermimic.materialized-world-plan.v1` plan supplies
ten literal world draws and their input/target normalizers instead of indices
into archived replay. Its optional `policy_directory` supplies the sampled
actor inputs, policy normalizers, and critic permutations. The adapter
retains the plan and checks that the result reports the selected batch in
every consuming stage. The sampler and trainer own the tensors. The adapter
does not apply the new policy to the collector. A receipt on this path
attests computation only, not live training or policy quality.

MoonRobo can invoke `drive_supermimic_outer.mbtx` as its external driver.
Pass the following fixed argument vector after Moon's `run` command;
MoonRobo appends `JOURNAL WORLD_PLAN [PREDECESSOR_JOURNAL]` for each outer:

```text
--target native DRIVER.mbtx -- MOON CONTROLLER.mbtx LUNAGRAD EXECUTABLE ARTIFACT ARCHIVE RIG DEVICE_RESERVE_BYTES UNIT_PREFIX
```

`MOON` and all paths must be absolute; `UNIT_PREFIX` must begin with
`lunagrad-banked-recorded-generation-` and be unique to the run. The live
driver derives a distinct unit name from the plan's outer index and uses
the existing recorded-generation receipt and successor rules. It makes
no deploy or qualification decision. MoonRobo applies the actor locally
and requests the next outer only after that succeeds.

When a live plan names `optimizer_anchor`, `ARCHIVE` must be that exact
canonical directory, exported by the resumed collector. The controller
checks the anchor's startup outer and the driver's archive path before
claiming any learner work. An equivalent path alias, even one that reads
the same checkpoint bytes and steps, is not the bound archive. A plan
without an anchor retains the existing recorded-archive behavior.

For a live run, append `--release-critic-scratch` after `UNIT_PREFIX`
in the driver's fixed arguments. In a direct controller invocation, put
the flag immediately after `DEVICE_RESERVE_BYTES`. It requires a complete
materialized world and policy capture and a canonical journal path. The
choice is part of the immutable claim, so a retained research journal cannot
be retroactively compacted by retrying it with the flag. After the generation
is verified and its receipt is synced, the controller unlinks only the six
raw and prepared critic tensor files. All three optimizer banks, scope
metadata, receipt and dispatch lineage remain. A retry after release or an
interrupted release verifies the same receipt without another worker. This
does not retire the collector's captures, replay segments, or old bank
generations.

The `.191` outer-64 fixture in
`~/Workspace/lunarein-generation-recovery-compact-20261203.JKpM60nt/journal`
finished `650/45/900` and released six files after committing the receipt.
Compared with outer 63 at identical tensor extents, allocated candidate
storage fell from 1,209,077,760 to 218,611,712 bytes. A fresh controller
recreated the same receipt with the six files already absent and one worker
start total. Changing the retention choice failed as a claim conflict; the
preserve-mode outer 63 also reopened without releasing its evidence.

To continue a recorded run, pass `WORLD_PLAN PREDECESSOR_JOURNAL` after the
device reserve (and retention flag, if selected). Use a new journal and a plan starting at the predecessor's
world step and immediately following its outer iteration. The adapter reads
the predecessor receipt and claims `successor.json` in that journal before
dispatching. A second child journal cannot claim the same predecessor.
LunaGrad reopens all three complete banks and the preceding critic's
normalizer. The successor critic uses trajectories from the **pre-update**
actor and the newly updated world. This is serial continuation of the
recorded computation, not authority to deploy a policy or to recover an
unresolved in-flight update. Preserve both journals and use their original
absolute paths on retry.

The physical `.191` successor restored `610/41/820` and finished
`620/42/840`. It used the previous critic's normalizer and the pre-update
actor for the new critic trajectories, rejected a competing child journal
before dispatch, and recreated its own receipt with one worker start total.

The scheduled `.191` run reached world 610, actor 41 and critic 820.
A duplicate while it ran and an alternate draw plan both failed before
dispatch. Removing the receipt from its normal location in the disposable
journal and reopening it reproduced the same receipt with one worker
start in the journal. The rerun reported `computed=false` and
`recovered_receipt=true`; it did not train a second time.

If the recorded worker finishes but its controller exits before creating the
receipt, a fresh controller with the exact same claim can verify the
worker's final generation marker, all three checkpoint banks, and the
world-to-rollout-to-critic handoffs, then recreate the receipt without
dispatch. A pre-existing candidate without a matching dispatch authorization
is not recoverable. Missing or invalid final evidence still fails closed; in
particular, this does not resume a partially executed optimizer step or repair a
corrupt receipt. Existing valid receipts remain readable.

Use `scripts/test_recorded_generation_recovery.mbtx` on a disposable journal
created for one real worker. It retains the original receipt and proves that
the recreated receipt is unchanged and the exact worker started only once.

Verified on .191 with `lunarein-generation-recovery-20261203-v1.FW1m2W`:
the request was refused during a real in-flight dispatch; after the worker
committed world/actor/critic steps 601/41/820, the receipt was set aside
in the disposable test journal. A fresh process recreated it byte for byte
with `computed=false recovered_receipt=true`, and the worker journal still
contained exactly one start. The older already-complete journal also
replayed without redispatch. These tests do not qualify or publish a robot
policy and do not exercise recovery of an interrupted optimizer.

## Research feedback diagnostic

Build `cmd/trace_probe` on the validation hosts with this module's sibling workspace. Use independent archives processed by the [MoonTown importer](../../adapters/moontown/README.md). The local CPU reference fits two separate two-class linear predictors. Neither predictor issues rollouts, modifies an actor nor publishes a candidate. Archives with only one class skip that predictor. This distinction matters when every method check is correct.

```sh
moon test cmd/trace_probe --target native -j 1
moon build cmd/trace_probe --target native -j 1
probe=./_build/native/debug/build/vectie/lunarein_lunagrad/cmd/trace_probe/trace_probe.exe
"$probe" fit "$TRAIN" "$TRAIN_SHA" "$NEW_CHECKPOINT"
# Transfer only the frozen checkpoint and retain its printed digest independently.
"$probe" evaluate "$TEST" "$TEST_SHA" "$CHECKPOINT" "$CHECKPOINT_SHA"
```

Each predictor starts at probability 0.5. Train 24 full-batch SGD steps at 0.25 with cross-entropy. Compare mean squared probability error (Brier, lower is better) with the initial 0.25. The loader rejects the original training archive or panel even when reserialized. Check dates and subjects separately since different panels can cover the same observations.

On 2026-12-15 a Phase 8.5 training archive had 6 rewarded groups among 11. Its discovery error fell to 0.232627. Two later MoonFish panels had 0/7 and 1/6, with errors of 0.269584 and 0.284310. No method updates were possible with 0/8 training regressions. Do not promote these diagnostic weights or interpret them as a language-model comparison.
