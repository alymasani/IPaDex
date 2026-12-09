# M1A Signing & Entitlements Assessment Report

**Date**: 2026-12-08
**Scope**: Standard Debug vs. MemoryEntitled Debug provisioning under the owner's Apple Development signing team on macOS 27.2.1 / Xcode 27.2.
**Sanitization**: Apple ID email, certificate SHA-1 fingerprint, Team ID, and device UDIDs are intentionally omitted from this tracked report.

---

## 1. Verified Signing Environment (`[V]`)

- **Signing Identity**: 1 valid `Apple Development` certificate found in the login keychain (`security find-identity -v -p codesigning`) `[V]`.
- **Account / Team Type**: **Free Personal Development Team** (`LocalProvision: True`, `IsXcodeManaged: True`, `TimeToLive: 7` days, 1 registered device in existing profiles) `[V]`.

---

## 2. Entitlement Provisioning Matrix (`[V]`)

Tested directly via `xcodebuild -allowProvisioningUpdates` against Apple's automatic provisioning service on 2026-12-08 (no provisioning profiles were manually altered):

| Entitlement / Capability | Configuration Tested | Personal Team Result | Evidence |
| :--- | :--- | :--- | :--- |
| `get-task-allow` (Standard debugging) | `Standard` (`com.macshift.m1a.deviceprobe`) | **PROVISIONED (`true`)** `[V]` | Verified in generated 7-day `iOS Team Provisioning Profile: com.macshift.m1a.deviceprobe` (`get-task-allow: True`). |
| `com.apple.developer.kernel.increased-memory-limit` | `MemoryEntitled` (`increased-memory-limit` only) | **PROVISIONED (`true`)** `[V]` | Verified in generated 7-day `iOS Team Provisioning Profile: com.macshift.m1a.deviceprobe.incmem` (`com.apple.developer.kernel.increased-memory-limit: True`, `get-task-allow: True`). |
| `com.apple.developer.kernel.extended-virtual-addressing` | Combined `MemoryEntitled` (`com.macshift.m1a.deviceprobe.memory`) | **REJECTED / BLOCKED** `[V]` `[B]` | Exact Xcode error: `Personal development teams, including "<OWNER>", do not support the Extended Virtual Addressing capability.` |
| Henge Main App (`get-task-allow` + `increased-memory-limit`) | `com.macshift.m1b.henge` (`Henge.personal.entitlements`) | **PROVISIONED (`true`)** `[V]` | Verified in generated 7-day `iOS Team Provisioning Profile: com.macshift.m1b.henge` (`get-task-allow`, `com.apple.developer.kernel.increased-memory-limit`). |
| Henge JIT Extension (`HengeJITHelper.appex`) | `com.macshift.m1b.henge.JITHelper` | **PROVISIONED (`true`)** `[V]` | Verified in generated 7-day `iOS Team Provisioning Profile: com.macshift.m1b.henge.JITHelper` (`get-task-allow`). |

> **Important Distinction (`[V]`)**: Provisioning profile contents prove Apple authorizes the entitlements for the Personal Team, **not** that the final device-signed binary has applied them at runtime. Actual `codesign -d --entitlements -` inspection on the Apple-Development-signed `.app` bundles remains gated on `BLK-002` (interactive macOS Keychain GUI "Always Allow" for `/usr/bin/codesign`). On the ad-hoc packaged `Henge.app` (`package_ipa.sh`), `codesign -d --entitlements -` verified `get-task-allow = true` and `com.apple.developer.kernel.increased-memory-limit = true` (`[V]`).

### Upstream Cross-Check with Henge `7b557301` (`[V]`)
Inspection of `research/upstream/Henge/ios/Henge/Henge.personal.entitlements` independently confirms this exact platform split:
- Henge ships a dedicated `Henge.personal.entitlements` for free Personal Teams containing **only** `get-task-allow` and `com.apple.developer.kernel.increased-memory-limit`.
- Henge explicitly notes that Personal Teams cannot sign `extended-virtual-addressing` or `dynamic-codesigning`.

---

## 3. Probe Entitlement Configuration Decision

- `experiments/m1a-device-probe/Standard.entitlements`: Empty `<dict/>` — Xcode merges `get-task-allow`, `application-identifier`, and `com.apple.developer.team-identifier` from the Standard Team Provisioning Profile.
- `experiments/m1a-device-probe/MemoryEntitled.entitlements`: Requests **only** `com.apple.developer.kernel.increased-memory-limit = true` (omitting `com.apple.developer.kernel.extended-virtual-addressing` because Apple rejects it on Personal Teams, and per M0B Risk #2 it may also conflict with 64 GiB debugger-assisted JIT virtual address placement).
- Both `Debug` (`Standard`) and `DebugMemoryEntitled` (`MemoryEntitled`) can therefore be provisioned and compared side-by-side on the physical M2 iPad under the owner's existing Personal Team!

---

## 4. Remaining Signing / Inspection Gate (`[B]`)

1. **Keychain `codesign` Authorization Prompt**: During the CLI `xcodebuild` signed build, `/usr/bin/codesign` paused awaiting interactive macOS Keychain permission ("Always Allow" / "Allow" for the `Apple Development` private key). Building once from Xcode GUI (or clicking **Always Allow** on the Keychain prompt during `run_m1a_mac.sh`) resolves this permanently.
2. **Post-Sign `codesign` Verification Command**: Once the owner unlocks/authorizes `codesign` (or builds in Xcode), run the following commands to record effective signed binary entitlements for both builds:
   ```bash
   codesign -d --entitlements :- \
     experiments/m1a-device-probe/DerivedData/Build/Products/Debug-iphoneos/M1ADeviceProbe.app
   codesign -d --entitlements :- \
     experiments/m1a-device-probe/DerivedData/Build/Products/DebugMemoryEntitled-iphoneos/M1ADeviceProbeMemory.app
   ```
3. **7-Day Personal Team Expiry**: Personal Team provisioning profiles expire after 7 days and must be re-signed weekly unless upgraded to a paid Apple Developer Program membership (also required if `extended-virtual-addressing` is ever needed later).
