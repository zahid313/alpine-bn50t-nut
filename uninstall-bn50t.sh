#!/bin/sh
# ==============================================================================
# Script: uninstall-bn50t.sh
# Target OS: Alpine Linux (OpenRC)
# Purpose: Completely remove NUT, custom OMRON driver, OpenRC services,
#          configurations, and runtime artifacts from Alpine Linux.
# ==============================================================================

set -e

# --- Color formatting ---
C_RESET="\033[0m"
C_BOLD="\033[1m"
C_GREEN="\033[32m"
C_YELLOW="\033[33m"
C_BLUE="\033[34m"
C_RED="\033[31m"

info() { printf "${C_BLUE}${C_BOLD}[INFO]${C_RESET} %s\n" "$1"; }
success() { printf "${C_GREEN}${C_BOLD}[SUCCESS]${C_RESET} %s\n" "$1"; }
warn() { printf "${C_YELLOW}${C_BOLD}[WARNING]${C_RESET} %s\n" "$1"; }

if [ "$(id -u)" -ne 0 ]; then
    printf "${C_RED}${C_BOLD}[ERROR]${C_RESET} This script must be run as root.\n"
    exit 1
fi

info "Starting complete removal of OMRON BN50T + NUT..."

# --- 1. Stop Services ---
info "Stopping OpenRC services and drivers..."
rc-service nut-upsmon stop >/dev/null 2>&1 || true
rc-service nut-upsd stop >/dev/null 2>&1 || true
NUT_CONFPATH=/etc/nut /usr/sbin/upsdrvctl stop >/dev/null 2>&1 || true

# --- 2. Terminate Background Daemons ---
killall upsd upsmon nutdrv_qx >/dev/null 2>&1 || true
sleep 1
killall -9 upsd upsmon nutdrv_qx >/dev/null 2>&1 || true

# --- 3. Disable Services ---
info "Removing OpenRC services from boot..."
rc-update del nut-upsd default >/dev/null 2>&1 || true
rc-update del nut-upsmon default >/dev/null 2>&1 || true
rc-service nut-upsd zap >/dev/null 2>&1 || true
rc-service nut-upsmon zap >/dev/null 2>&1 || true

# --- 4. Uninstall Packages ---
info "Uninstalling Alpine NUT packages..."
apk del nut nut-openrc >/dev/null 2>&1 || true

# --- 5. Remove Files and Directories ---
info "Removing installed binaries, configurations, and runtime directories..."
rm -rf /etc/nut
rm -rf /run/nut
rm -rf /usr/local/lib/nut
rm -f /usr/local/sbin/nut-upssched-cmd
rm -f /tmp/bn50t-qx.txt
rm -rf /tmp/nut

success "Uninstall complete! Your Alpine server is clean."
