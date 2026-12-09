# CLAUDE.md — IPaDex Engineering Guidelines

> Reconstructed from owner-supplied handoff on macOS and updated with corrected architecture boundaries.

## Project Summary

IPaDex is a personal-use, Samsung DeX-inspired local desktop environment for non-jailbroken iPadOS (target: iPad Pro 11-inch 4th gen, Apple M2, iPadOS 27.2.1 / `24B156`, expected 8 GB RAM pending physical confirmation). Technical feasibility of local macOS application execution (evaluating Henge and Husk behind replaceable runtime boundaries) takes priority over premature production UI development.

## Core Architectural Boundaries

- **IPaDex Desktop Shell**: desktop UI, dock/launcher, workspaces, file browsing, settings (future).
- **IPaDex Window Manager**: manages only application surfaces IPaDex can legitimately control (never assume control over arbitrary native iPadOS windows).
- **Application Execution Backend**: Henge and Husk evaluated as experimental execution technologies (not synonymous with IPaDex); Linux (`crate`) remains a legitimate alternative backend.
- **Native Display and Platform Layer**: public iPadOS display/scene interfaces, native rendering, input, memory, storage, and lifecycle — independently supporting built-in display, wired external monitors, and any additional displays exposed by iPadOS.
- **AirExtend Independence**: `/Users/alymasani/Projects/AirExtend` is completely separate and outside IPaDex's architecture. It is **not** IPaDex's display engine, rendering backend, window manager, dependency, or milestone prerequisite. Never modify, import, or link against AirExtend.

## Hard Constraints

1. **No jailbreaks, kernel exploits, or unauthorized entitlements.** Do not modify provisioning profiles to grant capabilities not authorized by the owner's signing team.
2. **Never modify `../AirExtend`.** Do not import its code, link against it, or make IPaDex milestones depend on it.
3. **Never commit secrets or excluded assets.** Upstream checkouts, IPSWs, dyld caches, OS images, Apple frameworks, `.mobileprovision` files, signing secrets, pairing files, DerivedData, and raw device telemetry containing UDIDs/serials/Apple IDs/team IDs must never be tracked in Git.
4. **8 GB RAM discipline.** Assume 8 GB unified memory until confirmed on hardware. Distinguish virtual reservation from committed physical footprint (`phys_footprint`) and dynamic `os_proc_available_memory()`. Never deliberately trigger Jetsam.
5. **Avoid vibe-coded architecture.** Keep code small, modular, proportional to demonstrated runtime capabilities, with explicit error handling and deterministic tests.

## Evidence & Reporting Discipline

Always tag claims with:
- `[I]` — Implemented.
- `[V]` — Verified through direct evidence.
- `[H]` — Hypothesis.
- `[D]` — Documented previously but not independently reverified.
- `[P]` — Pending.
- `[B]` — Blocked.

## Key References

- [docs/research/PROJECT_HANDOFF.md](docs/research/PROJECT_HANDOFF.md)
- [docs/research/SOURCE_INVENTORY.md](docs/research/SOURCE_INVENTORY.md)
- [docs/research/DECISION_REGISTER.md](docs/research/DECISION_REGISTER.md)
- [docs/research/BLOCKERS.md](docs/research/BLOCKERS.md)
- [docs/research/M1A_DEVICE_REPORT.md](docs/research/M1A_DEVICE_REPORT.md)
- [docs/research/M1A_SIGNING_REPORT.md](docs/research/M1A_SIGNING_REPORT.md)
- [docs/research/M1_TEST_PLAN.md](docs/research/M1_TEST_PLAN.md)
- [docs/research/M1B_RUNTIME_REPORT.md](docs/research/M1B_RUNTIME_REPORT.md)
