#!/bin/sh
# ==============================================================================
# Script: backup-bn50t.sh
# Target OS: Alpine Linux
# Purpose: Backup NUT configuration and compiled driver artifacts as per Step 11.
# ==============================================================================

set -e

C_RESET="\033[0m"
C_BOLD="\033[1m"
C_GREEN="\033[32m"

BACKUP="/root/nut-final-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP"

cp -a /etc/nut "$BACKUP/"
cp -a /usr/local/lib/nut "$BACKUP/" 2>/dev/null || true
cp -a /usr/local/sbin/nut-upssched-cmd "$BACKUP/" 2>/dev/null || true

printf "${C_GREEN}${C_BOLD}[SUCCESS]${C_RESET} Backup created at: %s\n" "$BACKUP"
