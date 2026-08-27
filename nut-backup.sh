#!/bin/sh
# ==============================================================================
# Script: nut-backup.sh
# Target: Alpine Linux
# Purpose: Backup NUT configs and custom compiled driver to /var/backups/nut/
# ==============================================================================

set -e

BACKUP_BASE_DIR="/var/backups/nut"
BACKUP="${BACKUP_BASE_DIR}/nut-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP"

if [ -d /etc/nut ]; then
    cp -a /etc/nut "$BACKUP/"
fi

if [ -d /opt/nut-bn50t ]; then
    cp -a /opt/nut-bn50t "$BACKUP/"
fi

# Also check legacy path if exists
if [ -d /usr/local/lib/nut ]; then
    cp -a /usr/local/lib/nut "$BACKUP/"
fi

printf "\033[32m[BACKUP CREATED]\033[0m Successfully saved to %s\n" "$BACKUP"
ls -lh "$BACKUP"
