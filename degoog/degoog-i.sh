#!/usr/bin/env bash
set -euo pipefail

CONTAINER_NAME="degoog"
PREFIX_DIR="${PREFIX:-/data/data/com.termux/files/usr}"
ROOTFS_DIR="${PREFIX_DIR}/var/lib/proot-distro/installed-rootfs/${CONTAINER_NAME}"

GREEN='\033[0;32m'
PURPLE='\033[0;35m'
RESET='\033[0m'

info() {
  printf '%b%s%b\n' "$PURPLE" "$1" "$RESET"
}

ok() {
  printf '%b%s%b\n' "$GREEN" "$1" "$RESET"
}

if ! command -v pkg >/dev/null 2>&1; then
  printf 'This script must be run inside Termux.\n' >&2
  exit 1
fi

if ! command -v proot-distro >/dev/null 2>&1; then
  info "Installing proot-distro..."
  pkg update -y
  pkg upgrade -y
  pkg install -y proot-distro
fi

if [ -d "$ROOTFS_DIR" ]; then
  printf 'Container "%s" already exists at %s. Aborting to avoid overwriting it.\n' "$CONTAINER_NAME" "$ROOTFS_DIR" >&2
  exit 1
fi

# Generate 32 random bytes as lowercase hex (64 chars) so .env needs no escaping.
DEGOOG_KEY="$(od -An -tx1 -N32 /dev/urandom | tr -d ' \n')"
if [ "${#DEGOOG_KEY}" -ne 64 ]; then
  printf 'Failed to generate 256-bit key.\n' >&2
  exit 1
fi

info "Creating Debian environment (${CONTAINER_NAME})..."
proot-distro install --override-alias "$CONTAINER_NAME" debian

info "Installing dependencies and degoog..."
proot-distro login "$CONTAINER_NAME" -- bash -s -- "$DEGOOG_KEY" <<'EOF'
set -euo pipefail
DEGOOG_KEY="$1"

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get upgrade -y
apt-get install -y git curl unzip ca-certificates

curl -fsSL https://bun.sh/install | bash
# Debian's default .bashrc returns early in non-interactive shells, so export bun directly.
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

git clone https://github.com/degoog-org/degoog.git "$HOME/degoog"
cd "$HOME/degoog"

bun install
bun run build

umask 077
printf 'DEGOOG_SETTINGS_PASSWORDS=%s\n' "$DEGOOG_KEY" > .env
EOF

ok "Installation complete."
printf '%bYour secure key is: %s  note: save it.%b\n' "$GREEN" "$DEGOOG_KEY" "$RESET"
info "Start with: proot-distro login ${CONTAINER_NAME} -- bash -lc 'export PATH=\$HOME/.bun/bin:\$PATH && cd \$HOME/degoog && bun run start'"