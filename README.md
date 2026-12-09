# IPaDex

> **Reconstruction Notice**: This workspace was reconstructed on macOS from the owner-supplied M0A/M0B/M1A handoff after the prior Windows research repository was not transferred to GitHub. Original Windows M0A/M0B reports and probe source files were not recovered.

IPaDex (MacShift workspace) is a personal-use, Samsung DeX-inspired desktop computing environment for non-jailbroken iPadOS, prioritizing technical feasibility of local macOS application execution before investing in production desktop UI.

## Intended Architecture & Ownership Boundaries

1. **IPaDex Desktop Shell** *(future)*: desktop interface, dock/launcher, task switching, workspace management, app discovery, settings, file browsing, user interaction.
2. **IPaDex Window Manager** *(future)*: managing only application surfaces IPaDex can legitimately control (placement, resizing, focus/stacking, minimize/restore, snapping, input routing, composition, display-aware workspaces). IPaDex does **not** assume control over arbitrary native iPadOS application windows.
3. **Application Execution Backend** *(experimental M1B+)*: evaluating Henge and Husk as experimental execution technologies (ARM64 Mach-O loading, dynamic libraries, Foundation/Swift/C++, AppKit shims, surface integration, lifecycle isolation) behind replaceable, narrowly scoped runtime interfaces. Henge and Husk are **not** synonymous with IPaDex; Linux (`crate`) remains an alternative backend if macOS compatibility is insufficient.
4. **Native Display and Platform Layer**: public iPadOS display and `UIWindowScene` interfaces, native rendering, input handling, memory management, storage access, app lifecycle, and independent support for the built-in iPad display, wired external monitors, and any additional displays exposed by iPadOS.

> **AirExtend Boundary**: `/Users/alymasani/Projects/AirExtend` is a completely independent research project focused solely on enabling wireless extended displays over AirPlay on iPadOS. AirExtend is **not** part of IPaDex's architecture, display engine, rendering backend, window manager, or milestone gates. IPaDex must work independently of AirExtend and simply consume whatever compatible display interfaces iPadOS exposes.

## Evidence Status Labels

- `[I]` — Implemented.
- `[V]` — Verified through direct evidence.
- `[H]` — Hypothesis.
- `[D]` — Documented previously but not independently reverified.
- `[P]` — Pending.
- `[B]` — Blocked.

## Workspace Layout

```text
IPaDex/
├── README.md
├── CLAUDE.md
├── AGENTS.md
├── .gitignore
├── docs/
│   └── research/
│       ├── PROJECT_HANDOFF.md
│       ├── SOURCE_INVENTORY.md
│       ├── DECISION_REGISTER.md
│       ├── BLOCKERS.md
│       ├── M1A_DEVICE_REPORT.md
│       ├── M1A_SIGNING_REPORT.md
│       ├── M1_TEST_PLAN.md
│       └── M1B_RUNTIME_REPORT.md
├── research/
│   └── upstream/               # Git-ignored targeted upstream checkouts (Henge, Husk)
└── experiments/
    └── m1a-device-probe/       # M1A SwiftUI device capability & controlled memory probe
```
