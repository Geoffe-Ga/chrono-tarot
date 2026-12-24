#!/usr/bin/env bash
# Install the pinned SwiftLint, SwiftFormat and (on macOS) XcodeGen into
# .tools, verified by SHA-256. Safe to run repeatedly: a tool already at the
# pinned version is left alone.
#
# Usage: scripts/tools/install.sh
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
readonly ROOT
readonly TOOLS_DIR="${ROOT}/.tools"
readonly BIN_DIR="${TOOLS_DIR}/bin"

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

# install_state <name> <version>: prints "current" when .tools/bin/<name> is
# already at <version>, and "missing" otherwise. It prints rather than returns
# a status so callers can test it without switching off set -e.
install_state() {
  local name="$1" version="$2"
  local stamp="${BIN_DIR}/.${name}.version"
  local installed=""
  if [[ -f ${stamp} ]]; then
    installed="$(<"${stamp}")"
  fi
  if [[ -x "${BIN_DIR}/${name}" && ${installed} == "${version}" ]]; then
    echo "current"
  else
    echo "missing"
  fi
}

# download_verified <name> <version> <url> <expected-sha256>
# Downloads a release zip, checks its SHA-256 and unpacks it into
# ${WORK_DIR}/<name>/out.
download_verified() {
  local name="$1" version="$2" url="$3" expected="$4"
  local work="${WORK_DIR}/${name}"
  mkdir -p "${work}"

  echo "Installing ${name} ${version}"
  curl --fail --silent --show-error --location --retry 3 --output "${work}/tool.zip" "${url}"

  local actual
  actual="$(set -e && sha256_of "${work}/tool.zip")"
  if [[ ${actual} != "${expected}" ]]; then
    die "${name} ${version} checksum mismatch: expected ${expected}, got ${actual}"
  fi

  unzip -q "${work}/tool.zip" -d "${work}/out"
}

# install_tool <name> <version> <url> <expected-sha256> <path-of-binary-in-zip>
# For a tool that is a single binary.
install_tool() {
  local name="$1" version="$2" url="$3" expected="$4" member="$5"
  local state
  state="$(set -e && install_state "${name}" "${version}")"
  if [[ ${state} == "current" ]]; then
    echo "${name} ${version} already installed"
    return
  fi

  download_verified "${name}" "${version}" "${url}" "${expected}"
  local out="${WORK_DIR}/${name}/out"
  mkdir -p "${BIN_DIR}"
  install -m 0755 "${out}/${member}" "${BIN_DIR}/${name}"
  echo "${version}" >"${BIN_DIR}/.${name}.version"
}

# install_tree <name> <version> <url> <expected-sha256> <directory-in-zip>
# For a tool that needs files beside its binary: XcodeGen reads its setting
# presets from ../share/xcodegen relative to bin/xcodegen. The whole directory
# goes to .tools/<name>, and .tools/bin/<name> runs its bin/<name>.
install_tree() {
  local name="$1" version="$2" url="$3" expected="$4" subdir="$5"
  local state
  state="$(set -e && install_state "${name}" "${version}")"
  if [[ ${state} == "current" ]]; then
    echo "${name} ${version} already installed"
    return
  fi

  download_verified "${name}" "${version}" "${url}" "${expected}"
  local out="${WORK_DIR}/${name}/out"
  rm -rf "${TOOLS_DIR:?}/${name}"
  mkdir -p "${BIN_DIR}"
  mv "${out}/${subdir}" "${TOOLS_DIR}/${name}"
  # A wrapper, not a symlink: XcodeGen finds its presets relative to the path
  # it was started by, and through a symlink that path is .tools/bin.
  rm -f "${BIN_DIR}/${name}"
  printf '#!/bin/sh\nexec "%s" "$@"\n' "${TOOLS_DIR}/${name}/bin/${name}" >"${BIN_DIR}/${name}"
  chmod 0755 "${BIN_DIR}/${name}"
  echo "${version}" >"${BIN_DIR}/.${name}.version"
}

main() {
  WORK_DIR="$(mktemp -d)"
  readonly WORK_DIR
  trap 'rm -rf "${WORK_DIR}"' EXIT

  local key
  key="$(set -e && platform_key)"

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

  if [[ ${key} == "MACOS" ]]; then
    install_tree xcodegen "${XCODEGEN_VERSION}" \
      "https://github.com/yonaskolb/XcodeGen/releases/download/${XCODEGEN_VERSION}/xcodegen.zip" \
      "${XCODEGEN_SHA256_MACOS}" xcodegen
  else
    echo "xcodegen: macOS-only, not installed on this platform"
  fi
}

main "$@"
