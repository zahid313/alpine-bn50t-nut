#!/bin/sh
# ==============================================================================
# Script: install-bn50t.sh
# Target OS: Alpine Linux (OpenRC)
# Purpose: Clean install of NUT with custom OMRON driver for BN50T.
# Based precisely on the "OMRON BN50T + Alpine Linux - Fresh Install Guide".
# ==============================================================================

set -e

# --- Configuration ---
NUT_USER="nut"
NUT_GROUP="nut"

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
error() { printf "${C_RED}${C_BOLD}[ERROR]${C_RESET} %s\n" "$1"; }

stop_all_nut_daemons() {
    rc-service nut-upsmon stop >/dev/null 2>&1 || true
    rc-service nut-upsd stop >/dev/null 2>&1 || true
    NUT_CONFPATH=/etc/nut /usr/sbin/upsdrvctl stop >/dev/null 2>&1 || true

    killall upsd upsmon nutdrv_qx >/dev/null 2>&1 || true
    sleep 1
    killall -9 upsd upsmon nutdrv_qx >/dev/null 2>&1 || true

    rc-service nut-upsd zap >/dev/null 2>&1 || true
    rc-service nut-upsmon zap >/dev/null 2>&1 || true

    rm -rf /run/nut/* /run/nut/.* 2>/dev/null || true
    sleep 2
}

# --- 0. Pre-flight Checks ---
info "Starting OMRON BN50T + Alpine Linux Fresh Setup..."

if [ "$(id -u)" -ne 0 ]; then
    error "This script must be run as root."
    exit 1
fi

if ! lsusb | grep -qi "0590:00b4"; then
    error "OMRON BN50T not detected on USB (ID 0590:00b4). Please check connection."
    exit 1
fi
success "UPS detected on USB."

# --- 2. Install build dependencies ---
info "Step 2: Installing build dependencies..."
apk add --no-cache \
    nut \
    nut-openrc \
    git \
    build-base \
    autoconf \
    automake \
    libtool \
    pkgconf \
    libusb-dev \
    bash \
    nss-dev

if ! pkg-config --modversion mozilla-nss >/dev/null 2>&1; then
    if ! pkg-config --modversion nss >/dev/null 2>&1; then
        error "mozilla-nss / nss not found via pkg-config."
        exit 1
    fi
fi
success "Build dependencies installed."

# Verify the nut user exists
if ! id "$NUT_USER" >/dev/null 2>&1; then
    warn "User $NUT_USER does not exist. Creating it (Alpine default)..."
    adduser -S -D -H -h /run/nut -s /sbin/nologin -G "$NUT_GROUP" -g "Network UPS Tools" "$NUT_USER" || true
fi

# Ensure nut user can run docker commands for shutdown hook
addgroup "$NUT_USER" docker 2>/dev/null || true

# --- 3. Build custom nutdrv_qx ---
info "Step 3: Building custom nutdrv_qx from source..."
cd /tmp
rm -rf /tmp/nut
git clone --depth 1 https://github.com/networkupstools/nut.git
cd /tmp/nut

export WITHOUT_NUT_AUGEAS=true
./autogen.sh
./configure \
  --prefix=/usr/local \
  --sysconfdir=/etc/nut \
  --with-statepath=/run/nut \
  --with-user="$NUT_USER" \
  --with-group="$NUT_GROUP" \
  --with-drvpath=/usr/local/lib/nut \
  --without-all \
  --with-drivers=nutdrv_qx \
  --with-usb=libusb-1.0 \
  --without-serial \
  --without-neon \
  --without-ssl \
  --with-doc=no

make -j2

if ! ./drivers/nutdrv_qx -h 2>&1 | grep -i omron >/dev/null; then
    error "Build failed or did not pick up OMRON support!"
    exit 1
fi
success "Custom driver built with OMRON support."

# --- 5. Install the driver permanently ---
info "Step 5: Installing driver to system..."
make install
if ! /usr/local/lib/nut/nutdrv_qx -h 2>&1 | grep -i omron >/dev/null; then
    error "Driver installation to /usr/local/lib/nut failed."
    exit 1
fi
success "Driver installed to /usr/local/lib/nut/nutdrv_qx"

# --- 6. Configure NUT ---
info "Step 6: Configuring NUT..."

# 6.1 Runtime directory
mkdir -p /run/nut
chown "$NUT_USER":"$NUT_GROUP" /run/nut
chmod 750 /run/nut

# 6.2 Standalone mode
cat > /etc/nut/nut.conf <<'EOF'
MODE=standalone
EOF

# 6.3 The BN50T device
cat > /etc/nut/ups.conf <<EOF
driverpath = /usr/local/lib/nut
statepath = /run/nut
user = root
group = $NUT_GROUP

[bn50t]
    driver = nutdrv_qx
    port = auto
    vendorid = 0590
    productid = 00b4
    subdriver = omron
    protocol = omron
    sdorder = -1
EOF

# 6.4 Local upsd listener
cat > /etc/nut/upsd.conf <<'EOF'
LISTEN 127.0.0.1 3493
EOF
success "NUT core configuration created."

# --- 8. Configure monitoring and automatic shutdown ---
info "Step 8: Configuring monitoring and automatic shutdown..."

# 8.1 Monitoring account
MONPASS="$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32)"
cat > /etc/nut/upsd.users <<EOF
[upsmon]
    password = $MONPASS
    actions = fsd
    upsmon primary
EOF

# 8.2 upsmon.conf
cat > /etc/nut/upsmon.conf <<EOF
MONITOR bn50t@localhost 1 upsmon $MONPASS primary
MINSUPPLIES 1
SHUTDOWNCMD "/sbin/poweroff"
POWERDOWNFLAG /run/nut/powerdown
RUN_AS_USER $NUT_USER
NOTIFYCMD /usr/sbin/upssched
NOTIFYFLAG ONLINE SYSLOG+EXEC
NOTIFYFLAG ONBATT SYSLOG+EXEC
NOTIFYFLAG LOWBATT SYSLOG
NOTIFYFLAG FSD SYSLOG
NOTIFYFLAG SHUTDOWN SYSLOG
FINALDELAY 5
EOF
unset MONPASS

chown root:"$NUT_GROUP" /etc/nut/upsd.users /etc/nut/upsmon.conf /etc/nut/nut.conf /etc/nut/ups.conf /etc/nut/upsd.conf 2>/dev/null || true
chmod 640 /etc/nut/*.conf /etc/nut/upsd.users 2>/dev/null || true

# 8.3 60-second on-battery timer
cat > /etc/nut/upssched.conf <<'EOF'
CMDSCRIPT /usr/local/sbin/nut-upssched-cmd
PIPEFN /run/nut/upssched.pipe
LOCKFN /run/nut/upssched.lock

AT ONBATT * START-TIMER onbattery 60
AT ONLINE * CANCEL-TIMER onbattery
EOF
chown root:"$NUT_GROUP" /etc/nut/upssched.conf 2>/dev/null || true
chmod 640 /etc/nut/upssched.conf 2>/dev/null || true

# 8.4 Shutdown trigger script
mkdir -p /usr/local/sbin
chmod 755 /usr/local/sbin

cat > /usr/local/sbin/nut-upssched-cmd <<'EOF'
#!/bin/sh
case "$1" in
    onbattery)
        if [ -f /etc/nut/enable-auto-shutdown ]; then
            logger -t nut-shutdown "BN50T remained on battery for 60 seconds; initiating graceful shutdown"
            echo "$(date): BN50T remained on battery for 60 seconds; initiating graceful shutdown" >> /var/log/nut-shutdown.log
            
            # Explicitly stop all running docker containers and save their IDs
            logger -t nut-shutdown "Stopping all Docker containers..."
            echo "$(date): Stopping all Docker containers..." >> /var/log/nut-shutdown.log
            if command -v docker >/dev/null 2>&1; then
                CONTAINERS=$(docker ps -q)
                if [ -n "$CONTAINERS" ]; then
                    echo "$CONTAINERS" > /var/log/docker-stopped-by-ups.list
                    docker stop $CONTAINERS 2>/dev/null || true
                fi
            fi
            
            /usr/sbin/upsmon -c fsd
        else
            logger -t nut-shutdown "DRY RUN: BN50T remained on battery for 60 seconds; PC would shut down now"
            echo "$(date): DRY RUN: BN50T remained on battery for 60 seconds; PC would shut down now" >> /var/log/nut-shutdown.log
        fi
        ;;
esac
EOF
chmod 755 /usr/local/sbin/nut-upssched-cmd
touch /etc/nut/enable-auto-shutdown

# Pre-create the log files so the 'nut' user has permission to write to them during a power event
touch /var/log/nut-shutdown.log
chown "$NUT_USER":"$NUT_GROUP" /var/log/nut-shutdown.log
chmod 777 /var/log/nut-shutdown.log

touch /var/log/docker-stopped-by-ups.list
chown "$NUT_USER":"$NUT_GROUP" /var/log/docker-stopped-by-ups.list
chmod 664 /var/log/docker-stopped-by-ups.list

success "Monitoring and shutdown trigger logic configured."

# --- 9. Configure delayed Docker start on boot ---
info "Step 9: Configuring delayed Docker container start on boot..."
mkdir -p /etc/local.d
cat > /etc/local.d/docker-delayed-start.start <<'EOF'
#!/bin/sh
# Fork to background so it doesn't block the boot process
(
    sleep 60
    if [ -s /var/log/docker-stopped-by-ups.list ] && command -v docker >/dev/null 2>&1; then
        logger -t docker-delayed-start "60 seconds elapsed since boot; restoring Docker containers stopped by UPS..."
        CONTAINERS=$(cat /var/log/docker-stopped-by-ups.list)
        if [ -n "$CONTAINERS" ]; then
            docker start $CONTAINERS >/dev/null 2>&1 || true
        fi
        # Clear the list so it doesn't trigger on normal manual reboots
        > /var/log/docker-stopped-by-ups.list
    fi
) &
EOF
chmod +x /etc/local.d/docker-delayed-start.start
rc-update add local default >/dev/null 2>&1 || true
success "Delayed Docker startup script configured."



# --- 10. Start the driver and upsd (and 10.1 upsmon) ---
info "Step 10: Starting and enabling OpenRC services..."

stop_all_nut_daemons

rc-service nut-upsd start || warn "rc-service nut-upsd start returned non-zero code"
sleep 2
rc-service nut-upsmon start || warn "rc-service nut-upsmon start returned non-zero code"

rc-update add nut-upsd default >/dev/null 2>&1 || true
rc-update add nut-upsmon default >/dev/null 2>&1 || true

success "Installation Complete! Services started."

cat << 'EOF'
----------------------------------------------------------------------
  Installation Complete! UPS is running in LIVE MODE.
----------------------------------------------------------------------
Your server will now automatically and gracefully shut down
if the UPS remains on battery power for 60 seconds!

To safely test the shutdown (WARNING: will power off server!):
  1. Unplug BN50T wall/mains power.
  2. Wait 65 seconds. The server will safely shut down.
  3. Reconnect mains power and turn server back on.
  
To query real-time UPS telemetry anytime:
  upsc bn50t@localhost
----------------------------------------------------------------------
EOF
