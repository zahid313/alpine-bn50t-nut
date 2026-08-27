#!/bin/sh
# ==============================================================================
# Script: arm-shutdown.sh
# Purpose: Toggle or check the automatic shutdown arming state for BN50T on Alpine
# ==============================================================================

FLAG="/etc/nut/enable-auto-shutdown"

case "$1" in
    arm|enable|on)
        touch "$FLAG"
        printf "\033[32m[ARMED]\033[0m Automatic shutdown is ENABLED. The server will power off after 60s on battery.\n"
        ;;
    disarm|disable|off)
        rm -f "$FLAG"
        printf "\033[33m[DISARMED]\033[0m Automatic shutdown is DISABLED (Dry-Run mode). Events will only be logged.\n"
        ;;
    status|"")
        if [ -f "$FLAG" ]; then
            printf "\033[32m[STATUS: ARMED]\033[0m Automatic shutdown is currently ACTIVE.\n"
            printf "To disarm: %s disarm\n" "$0"
        else
            printf "\033[33m[STATUS: DRY-RUN]\033[0m Automatic shutdown is DISARMED (Safe testing mode).\n"
            printf "To arm:   %s arm\n" "$0"
        fi
        ;;
    *)
        printf "Usage: %s [arm|disarm|status]\n" "$0"
        exit 1
        ;;
esac
