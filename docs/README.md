# LunaRein documentation index

Start with the repository overview in [README.md](../README.md) or the Chinese guide in [README_CN.md](../README_CN.md).

## Core specifications

- [PRODUCT_CONTRACT.md](PRODUCT_CONTRACT.md): Owned scope, external runtime boundaries, canonical trajectory evidence, policy lineage rules, and v1 non-goals.
- [ARCHITECTURE.md](ARCHITECTURE.md): Dependency direction across contracts, algorithms, protocols, orchestrators, and adapters, alongside the round state machine and failure model.
- [PLAN.md](PLAN.md): Phase-by-phase implementation status and open release gates for physical qualification and operations.
- [DEBT_POLICY.md](DEBT_POLICY.md): Structural budgets, file size limits, extension rules, and the pre-merge review checklist.

## Engineering references

- [project/HANDOFF.md](project/HANDOFF.md): Module entry points, native verification commands, boundary checks, and operational notes for contributors.
- [SLIME_REFERENCE.md](SLIME_REFERENCE.md): Behavioral comparison against SLIME and the design choices LunaRein deliberately rejects.
- [LunaGrad trainer adapter](../integrations/lunagrad/README.mbt.md): Separate optional native module exercising a bounded masked policy update and restart-safe filesystem publication.
