# LunaRein engineering handoff

## 2026-12-15 · MoonTown research prompts

The [research importer](../../adapters/moontown/README.md) uses the native SHA-256 implementation and typed evidence joins. Keep teacher observations outside policy generations. Missing checks have no method field. The signed difference is measured in case counts, and a baseline is comparable only within a participant and a batch size.

This note collects the repository entry points, verification commands, and recurring guardrails for day-to-day work on `vectie/lunarein`.

## Repository entry points

- Root module metadata lives in [moon.mod](../../moon.mod) with `preferred_target = "native"`.
- Contract packages (`contracts/identity`, `trajectory`, `reward`, `experiment`, `staleness`, `update`) hold immutable lineage and evidence types with zero runtime or I/O dependencies.
- Algorithm packages (`algorithms/advantage`, `algorithms/correction`) implement deterministic CPU calculations for REINFORCE, reference KL, GRPO, GAE/PPO, and bounded stale-replay importance correction.
- Protocol packages (`protocols/version`, `rollout`, `trainer`, `publication`) define the versioned v1 wire contracts shared with external runtimes.
- Orchestrator packages (`orchestrator/round`, `cycle`, `pipeline`) enforce single-generation round transitions, multi-group update cycles, serialized policy lineage, and backpressure.
- Native publication lives in `adapters/publication_fs`, which checks chunk and full-artifact SHA-256 digests, validates safetensors headers, and installs candidate directories atomically without overwrite.
- Optional trainer integration sits in the standalone module [integrations/lunagrad/README.mbt.md](../../integrations/lunagrad/README.mbt.md). Core packages never import it.

## Verification commands

Run these commands from the repository root after changes or at a phase boundary:

~~~sh
moon info
moon fmt
moon check --target native --deny-warn --warn-list +73
moon test --target native --deny-warn --warn-list +73
scripts/validate-boundaries.sh
~~~

Inspect `.mbti` diffs after `moon info` to confirm public interface changes are intentional. Do not suppress warnings or skip tests to pass a gate.

## Operational and development guardrails

- Architectural layering is enforced by [scripts/validate-boundaries.sh](../../scripts/validate-boundaries.sh). Core packages must never import `vectie/lunaflux`, `vectie/lunanexa`, Python, PyTorch, Ray, Megatron, or SGLang, and lower layers cannot import upper layers.
- Untyped escape hatches (`Any` or `Map[String, ...]`) are blocked in core `.mbt` files by the boundary script. Add typed evidence structs or a focused strategy package when extending behavior.
- Source files (`.mbt`, `.c`, `.h`) must stay under 800 lines, and cohesive files under 500 lines are preferred per [DEBT_POLICY.md](../DEBT_POLICY.md).
- Keep model logprobs and actual sampling logprobs separate. Never substitute one for the other or derive loss masks from caller-supplied parallel arrays.
- V1 serializes optimizer and publication generations with at most one pending generation. Concurrent speculative generations, cross-process transport qualification, in-flight orchestration recovery, and operational CLI commands remain open release gates tracked in [PLAN.md](../PLAN.md).
- For the optional LunaGrad pilot, keep its journal directory dedicated and durable across restarts. Never clear `claim.json` to force a retry after an interrupted step.

## 2026-12-15 · MoonTown diagnostic

- `adapters/moontown --probe` exports pooled numeric features. Ignoring repeated proposals at export prevents an agreed result from multiplying its training weight. Exclude baseline-free checks and skip single-class updates. These files cannot supply token evidence.
- Test the optional `integrations/lunagrad/cmd/trace_probe` module separately. A core test pass does not exercise the LunaGrad optimizer. Reuse the same frozen checkpoint and ensure the evaluation panel represents independent evidence before claiming transfer.
