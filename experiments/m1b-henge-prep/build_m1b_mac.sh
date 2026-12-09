#!/usr/bin/env bash
set -euo pipefail

# Reproducible M1B build & host-test driver for pinned Henge + Husk on macOS.
# Keeps all upstream checkouts inside git-ignored research/upstream/.
# Does NOT download a macOS IPSW or touch /Users/alymasani/Projects/AirExtend.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
UPSTREAM="${REPO_ROOT}/research/upstream"
HENGE_DIR="${UPSTREAM}/Henge"
HUSK_DIR="${UPSTREAM}/Husk"
PATCH_FILE="${REPO_ROOT}/research/patches/henge-7b557301-tl-makefile-map-names.patch"

HENGE_COMMIT="7b557301195f130f900b1b4cd105c9ecf0fbc109"
HUSK_COMMIT="29abb512d81bf8cc08babcbe7f7007cb557208ef"

export PATH="${HOME}/.cargo/bin:/opt/homebrew/bin:${PATH}"

echo "=== Verifying M1B Build Prerequisites ==="
for tool in xcodegen meson ninja pkg-config cmake rustc cargo; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "ERROR: Missing required tool: ${tool}" >&2
    exit 1
  fi
done

mkdir -p "${UPSTREAM}"

if [[ ! -d "${HENGE_DIR}/.git" ]]; then
  git clone --filter=blob:none https://github.com/Leviidev/Henge.git "${HENGE_DIR}"
fi
git -C "${HENGE_DIR}" checkout -f "${HENGE_COMMIT}"

if git -C "${HENGE_DIR}" apply --check "${PATCH_FILE}" 2>/dev/null; then
  echo "=== Applying documented tl/Makefile compatibility patch ==="
  git -C "${HENGE_DIR}" apply "${PATCH_FILE}"
fi

if [[ ! -d "${HUSK_DIR}/.git" ]]; then
  mkdir -p "${HUSK_DIR}"
  git -C "${HUSK_DIR}" init
  git -C "${HUSK_DIR}" remote add origin https://github.com/Leviidev/Husk.git
  git -C "${HUSK_DIR}" fetch --depth=1 origin "${HUSK_COMMIT}"
  git -C "${HUSK_DIR}" checkout FETCH_HEAD
fi

echo "=== Fetching & Building Minimal Husk iOS Dependencies (libffi, glib, libslirp, rppairing) ==="
bash -c '
set -euo pipefail
HUSK_ROOT="$1"
. "$HUSK_ROOT/scripts/sources.sh"
DL="$HUSK_ROOT/third_party/sources"
SRC="$HUSK_ROOT/third_party/build"
mkdir -p "$DL" "$SRC"
for u in "$FFI_SRC" "$GLIB_SRC" "$SLIRP_SRC"; do
  f="$DL/$(basename "$u")"
  if [ ! -s "$f" ]; then
    curl -fL --retry 3 --retry-delay 3 -o "$f.part" "$u"
    mv "$f.part" "$f"
  fi
  stamp="$SRC/.unpacked-$(basename "$u")"
  if [ ! -f "$stamp" ]; then
    tar -xf "$f" -C "$SRC"
    touch "$stamp"
  fi
done
cd "$HUSK_ROOT"
bash scripts/build_ios.sh libffi glib libslirp
bash scripts/build_rppairing_ios.sh
' _ "${HUSK_DIR}"

export HUSK="${HUSK_DIR}"
export IOS_DEPS="${HUSK_DIR}/build/ios-arm64/sysroot"

echo "=== Copying Prebuilt Husk Dependencies into Henge/ios/deps ==="
(cd "${HENGE_DIR}" && zsh ios/scripts/fetch_deps.sh)

echo "=== Running Henge Host-Side tl/ Tests ==="
make -C "${HENGE_DIR}/tl" test
make -C "${HENGE_DIR}/tl" ios-lib

echo "=== Building Henge iOS Engine, Restore Stack & Sample DMG ==="
(cd "${HENGE_DIR}" && zsh tools/build_ios_restore.sh)
(cd "${HENGE_DIR}" && make ios-lib build/henge-agent.gz build/tl-samples.dmg)

echo "=== Generating Henge.xcodeproj via XcodeGen ==="
(cd "${HENGE_DIR}/ios" && xcodegen generate)

echo "=== Packaging Ad-Hoc Personal-Entitlement Henge IPA ==="
OUT_IPA="${HENGE_IPA_OUT:-/tmp/Henge-m1b-personal.ipa}"
(cd "${HENGE_DIR}" && HENGE_ENTITLEMENTS="Henge/Henge.personal.entitlements" HENGE_IPA_OUT="${OUT_IPA}" zsh ios/scripts/package_ipa.sh)

echo "=== M1B Host Build Pipeline Complete: ${OUT_IPA} ==="
