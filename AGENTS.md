# AGENTS.md — Agent Operational Rules

> Reconstructed from owner-supplied handoff on macOS.

## Workflow Rules

- **Single-agent, quota-efficient execution**: Avoid spawning subagents unless explicitly instructed by the owner.
- **Targeted upstream inspection**: Do not indiscriminately clone all supporting repositories or repeatedly re-read upstream trees. Pin exact commits and inspect only what is required for the active milestone.
- **Verify locally before trusting assumptions**: Check actual host OS/Xcode/Swift/SDK versions, signing identities, and connected hardware rather than assuming handoff values.
- **Stop cleanly at manual gates**: When blocked by an owner action (connecting/trusting iPad, Developer Mode, Apple account sign-in, team upgrade, or milestone approval), complete all safe independent work, document exact owner instructions, and stop.

## Non-Negotiable Safety & Policy Rules

- Read-only access to `../AirExtend`; never modify it or copy firmware dumps.
- No privileged/jailbreak/entitlement bypass attempts.
- Sanitize all exported telemetry and tracked documentation (no UDIDs, serial numbers, Apple ID emails, certificate fingerprints, team signing secrets, or pairing files).
- Preserve provenance labels (`[V]`, `[D]`, `[H]`, `[B]`, `[U]`) across all docs and reports.
- Do not push to GitHub or create remotes without owner approval.
