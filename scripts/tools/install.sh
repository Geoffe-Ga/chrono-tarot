#!/usr/bin/env bash
# Install the pinned SwiftLint and SwiftFormat into .tools/bin, verified by
# SHA-256. Safe to run repeatedly: a tool already at the pinned version is
# left alone.
#
# Usage: scripts/tools/install.sh
set -euo pipefail

ROOT="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
readonly ROOT
readonly BIN_DIR="${ROOT}/.tools/bin"

# shellcheck source=scripts/tools/versions.env
source "${ROOT}/scripts/tools/versions.env"

die() {
  echo "install.sh: $*" >&2
  exit 1
}

# Prints the platform key used in versions.env: MACOS, LINUX_X86_64 or
# LINUX_AARCH64.
platform_key() {
  local os arch
  os="$(uname -s)"
  arch="$(uname -m)"
  case "${os}/${arch}" in
    Darwin/*) echo "MACOS" ;;
    Linux/x86_64) echo "LINUX_X86_64" ;;
    Linux/aarch64 | Linux/arm64) echo "LINUX_AARCH64" ;;
    *) die "unsupported platform ${os}/${arch}" ;;
  esac
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

# install_tool <name> <version> <url> <expected-sha256> <path-of-binary-in-zip>
install_tool() {
  local name="$1" version="$2" url="$3" expected="$4" member="$5"
  local stamp="${BIN_DIR}/.${name}.version"

  local installed=""
  if [[ -f ${stamp} ]]; then
    installed="$(<"${stamp}")"
  fi
  if [[ -x "${BIN_DIR}/${name}" && ${installed} == "${version}" ]]; then
    echo "${name} ${version} already installed"
    return
  fi

  local work="${WORK_DIR}/${name}"
  mkdir -p "${work}"

  echo "Installing ${name} ${version}"
  curl --fail --silent --show-error --location --retry 3 --output "${work}/tool.zip" "${url}"

  local actual
  actual="$(sha256_of "${work}/tool.zip")"
  if [[ ${actual} != "${expected}" ]]; then
    die "${name} ${version} checksum mismatch: expected ${expected}, got ${actual}"
  fi

  unzip -q "${work}/tool.zip" -d "${work}/out"
  mkdir -p "${BIN_DIR}"
  install -m 0755 "${work}/out/${member}" "${BIN_DIR}/${name}"
  echo "${version}" >"${stamp}"
}

main() {
  WORK_DIR="$(mktemp -d)"
  readonly WORK_DIR
  trap 'rm -rf "${WORK_DIR}"' EXIT

  local key
  key="$(platform_key)"

  local lint_asset lint_member format_asset format_member
  case "${key}" in
    MACOS)
      lint_asset="portable_swiftlint.zip"
      lint_member="swiftlint"
      format_asset="swiftformat.zip"
      format_member="swiftformat"
      ;;
    LINUX_X86_64)
      lint_asset="swiftlint_linux_amd64.zip"
      lint_member="swiftlint"
      format_asset="swiftformat_linux.zip"
      format_member="swiftformat_linux"
      ;;
    LINUX_AARCH64)
      lint_asset="swiftlint_linux_arm64.zip"
      lint_member="swiftlint"
      format_asset="swiftformat_linux_aarch64.zip"
      format_member="swiftformat_linux_aarch64"
      ;;
    *) die "no release assets are pinned for platform ${key}" ;;
  esac

  local lint_sha_var="SWIFTLINT_SHA256_${key}"
  local format_sha_var="SWIFTFORMAT_SHA256_${key}"

  install_tool swiftlint "${SWIFTLINT_VERSION}" \
    "https://github.com/realm/SwiftLint/releases/download/${SWIFTLINT_VERSION}/${lint_asset}" \
    "${!lint_sha_var}" "${lint_member}"

  install_tool swiftformat "${SWIFTFORMAT_VERSION}" \
    "https://github.com/nicklockwood/SwiftFormat/releases/download/${SWIFTFORMAT_VERSION}/${format_asset}" \
    "${!format_sha_var}" "${format_member}"
}

main "$@"
