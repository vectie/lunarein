# LunaRein implementation guide

LunaRein is a documentation-first MoonBit-native control plane for language-
model reinforcement learning. Before implementation, read `README.mbt.md`,
`docs/PRODUCT_CONTRACT.md`, `docs/ARCHITECTURE.md`, `docs/PLAN.md`, and
`docs/DEBT_POLICY.md`.

## Working style

- Work from first principles: establish the real user goal, constraints, and
  success criteria before choosing an implementation. Use the existing task
  context to resolve routine choices and continue authorized work.
- Fix bugs at the root cause; do not cover symptoms with unrelated patches.
- Read `docs/project/HANDOFF.md` before each new task when it exists, and record
  newly discovered pitfalls there. Create it when there is a pitfall to record.
- Include performance cost in production design and acceptance, including
  startup, rendering, interaction latency, and build/link time where relevant.
- Use focused checks while iterating. Complete the required checks for the
  finished change; broaden or repeat testing when a failure, new change, or
  unresolved risk warrants it.

## UI/UX

- Avoid unnecessary secondary labels and descriptions; let the layout explain
  relationships and the next action.
- Every element must serve a clear user purpose. Remove slogans, decoration,
  duplicate information, and repeated status or counts.
- Show explanations for abnormal states or required actions. Put secondary
  details behind progressive disclosure, close to the work they explain.
  Keep errors, recovery actions, and consequential choices visible.
- Stay consistent with existing screens. Prefer removing or simplifying over
  adding; a local change should not trigger a whole-page redesign.
- A first-time user should understand what to click next and what will happen.
  Keep task, sources, and output connected; open related tools locally and
  provide a clear return path when navigation is necessary.
- Follow `../moonvis/docs/ICON_LANGUAGE.md`. Use this project's existing shared styles and icon
  helpers; refer to MoonDesk's
  `../moondesk/ui/rabbita-desk/styles/type-hierarchy.css` for the shared control
  hierarchy. Align typography, control heights, spacing, corners, and row/column
  baselines across pages, drawers, and dialogs.
- Use the established icon set for familiar, repeated actions, with localized
  accessible names and tooltips. Keep meaningful names and necessary form
  labels; do not make users guess an unfamiliar action from an icon.
- Localize system labels consistently in the selected language. Preserve
  actual filenames, paths, identifiers, and user-authored content.
- Give empty, loading, and error states distinct behavior with concise copy.
  Avoid duplicate empty messages, filters with nothing to filter, and actions
  that only open an empty surface.
- Verify changed layouts and interactions in the relevant UI states. When the
  task includes a packaged-app update, install the new resources and verify
  the actual app as well as the browser preview.

## Product boundary

LunaRein owns policy-generation lineage, rollout-group coordination, immutable
trajectory evidence, scoring joins, advantage construction, update scheduling,
checkpoint-publication coordination, and bounded stale replay.

LunaFlux remains an opaque rollout and scoring runtime. LunaNexa remains the
fleet and deployment controller. LunaRein must not import either repository.

## Language and runtime

- Write first-party control-path code in MoonBit targeting native builds.
- Do not add Python, Ray, PyTorch, Megatron, or SGLang to the production control
  plane.
- Backend adapters use narrow versioned protocols and typed capabilities.
- Every trajectory and score remains bound to an exact policy generation.
- Native and accelerator resources require explicit deterministic release.

## Debt controls

- No global argument/configuration object.
- No catch-all sample record, metadata map, or `Any`-shaped extension surface.
- No runtime-loaded source hook or import-path plugin.
- V1 permits one pending optimizer/publication generation. Future concurrency
  must reuse the same state machine and first add in-flight recovery and
  aggregate resource gates.
- Backend-specific vocabulary stays in backend adapter packages.
- Public concrete types belong to the public package that owns them.
- Prefer files below 500 lines. Files above 800 lines require an architecture
  decision and split plan.

## Validation

At a completed phase boundary run:

~~~sh
moon info
moon fmt
moon check --target native --deny-warn --warn-list +73
moon test --target native --deny-warn --warn-list +73
scripts/validate-boundaries.sh
~~~
