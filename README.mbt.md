# LunaRein

[中文文档](README_CN.md)

**LunaRein** is a MoonBit-native control plane for language-model reinforcement
learning. The name is exactly `Luna` + `Rein`.

LunaRein takes the core dataflow demonstrated by SLIME (rollout generation,
behavior logprobs, rewards, advantages, training updates, and policy weight
synchronization) and rebuilds it around explicit ownership and versioned
contracts.

~~~text
environment / prompt source
          |
          v
rollout runtime ----> immutable trajectories ----> reward and score providers
   (LunaFlux)                 |                            |
                              +------------+---------------+
                                           v
                                  advantage construction
                                           |
                                           v
                                      trainer runtime
                                           |
                                           v
                                next policy generation
~~~

## Product boundary

LunaRein owns:

- exact policy-generation lineage
- rollout groups and immutable token-aligned trajectory evidence
- distinct model and sampling logprob semantics
- reward, reference-score, and advantage joins
- deterministic round/update state
- checkpoint-publication protocol ownership
- typed protocols for rollout, scoring, reward, and trainer runtimes

LunaRein does not own:

- model serving, KV memory, token scheduling, or kernels (LunaFlux)
- fleet placement, node lifecycle, or tenant policy (LunaNexa)
- a general agent framework, sandbox platform, or application runtime
- arbitrary Python hooks, backend argument pass-through, or runtime code loading

## Implemented v1 core

The native control-plane library now contains:

- `contracts/identity`, `trajectory`, `reward`, `experiment`, and `update` for
  exact lineage and immutable evidence
- `protocols/rollout` for bounded N-slot generation and teacher-forced scoring
- `algorithms/advantage` for REINFORCE, reference-KL, GRPO, and GAE/PPO targets
- `protocols/trainer` and `protocols/publication` for optimizer-step evidence
  and a fail-closed publication state model
- `adapters/publication_fs` for byte-verifying, atomic, no-overwrite
  safetensors publication with exact-digest restart recovery
- `orchestrator/round` and `orchestrator/cycle` for one generation-bound
  multi-group rollout-to-committed-policy state machine
- `orchestrator/pipeline` for serialized committed lineage, backpressure, and
  pipeline-owned bounded stale replay with typed importance correction

The end-to-end tests execute the complete in-memory protocol flow. LunaFlux and
a selected trainer can implement those protocols without a source dependency on
LunaRein.

The optional [LunaGrad adapter](integrations/lunagrad/README.mbt.md) exercises
one masked policy update and filesystem publication across process restarts.
It is a separate module, not a dependency of the core.

The [MoonTown importer](adapters/moontown/README.md) validates reviewed research evidence and prepares inputs for fresh sampling. It never admits teacher responses as policy trajectories.

The repository does not yet claim full physical production readiness. A
qualified LunaFlux numerical adapter, one selected trainer adapter, transport
qualification, in-flight orchestration recovery, operational commands, and
long-running physical campaigns remain explicit release gates in the plan.

## Validation

~~~sh
moon info
moon fmt
moon check --target native --deny-warn --warn-list +73
moon test --target native --deny-warn --warn-list +73
scripts/validate-boundaries.sh
~~~

Validated on 2026-11-20 with MoonBit v0.10.15: both native warning-denied
commands pass with warning 73 enabled, all 99 native tests pass, and the
dependency/debt boundary check passes. Derived trait methods now have explicit
method declarations, test-only imports use test scopes, and publication-open
failure cleanup uses a scoped `errdefer`. No warnings or tests were disabled.

See [the product contract](docs/PRODUCT_CONTRACT.md),
[architecture](docs/ARCHITECTURE.md), [implementation plan](docs/PLAN.md),
[debt policy](docs/DEBT_POLICY.md), and
[SLIME reference notes](docs/SLIME_REFERENCE.md).
