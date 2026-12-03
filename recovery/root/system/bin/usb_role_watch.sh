#!/system/bin/sh
# Follow the Type-C role automatically so OTG storage / keyboard / mouse work
# without pressing Mount -> USB Role (a146p).
#
# Why this is needed:
#   The bootloader passes usb_notify_layer.usb_restrict=1 on this model. In
#   drivers/usb/notify/usb_notify.c, reserve_state_check() returns immediately
#   when usb_restrict == 1, *before* it clears booting_delay_sec. As a result
#   every later VBUS/host event is stored as a "reserve event" and never
#   delivered, so the kernel never calls the MUSB role switch on its own.
#   usb_restrict.sh forces cmode=3 to get adb anyway, which is also what keeps
#   an OTG device from being enumerated.
#
#   The Type-C controller is not affected by usb_restrict. It detects the OTG
#   adapter (CC attach as source), enables the charger's 5 V boost through
#   extcon (visible as vbus_switch=1), and disables it on detach. This service
#   mirrors that state into MUSB, which is exactly what the GUI button does:
#
#     vbus 0 -> 1: OTG device attached -> cmode=2 (host) + power cycle + rescan
#     vbus 1 -> 0: OTG device removed  -> cmode=3 (device, adb works again)
#
#   A manual switch is not undone until the cable changes, because the loop
#   only acts on a vbus_switch transition.
#
#   Without usb_restrict=1 the kernel already handles the role switch, so this
#   service stays idle instead of fighting it.
#
# a146p paths:
#   cmode       /sys/class/udc/musb-hdrc/device/cmode (UDC name is unchanged
#               even though the glue platform device is renamed to "mt_usb")
#   vbus_switch /sys/devices/platform/extcon_usb/vbus_switch (DT node
#               /extcon_usb); the class symlink is used as a fallback.
CMODE=/sys/class/udc/musb-hdrc/device/cmode
VBUS_LIST="/sys/devices/platform/extcon_usb/vbus_switch /sys/class/extcon/extcon0/device/vbus_switch"
RESTRICT=/sys/module/usb_notify_layer/parameters/usb_restrict
LOG=/tmp/usb_role_watch.log

log() {
    msg="usb_role_watch: $*"
    echo "$msg" >> "$LOG"
    # Also mirror to the kernel log so twrp-diag's dmesg section shows the
    # actions even when /tmp is read after the fact.
    echo "<6>$msg" > /dev/kmsg 2>/dev/null
}

vbus_node() {
    for path in $VBUS_LIST /sys/devices/platform/extcon_usb/*/vbus_switch \
                /sys/class/extcon/*/device/vbus_switch /sys/class/extcon/*/vbus_switch; do
        if [ -w "$path" ]; then
            echo "$path"
            return 0
        fi
    done
    return 1
}

read_vbus() {
    node=$(vbus_node) || {
        echo "?"
        return 1
    }
    cat "$node" 2>/dev/null | tr -d ' \t\r\n'
}

set_vbus() {
    node=$(vbus_node) || return 1
    echo "$1" > "$node" 2>/dev/null
}

# A synchronous SCSI scan can block for many seconds while a slow or broken
# device retries enumeration. Run the scan in a background worker instead, so
# the vbus poll loop keeps running and cannot miss an unplug/replug. The
# worker retries for a few seconds to give a slow-but-healthy device a nudge,
# and only one worker exists at a time.
RESCAN_PID=/tmp/usb_role_rescan.pid
rescan_bg() {
    if [ -f "$RESCAN_PID" ]; then
        pid=$(cat "$RESCAN_PID" 2>/dev/null)
        [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null && return 0
    fi
    (
        i=0
        while [ "$i" -lt 4 ]; do
            for scan in /sys/class/scsi_host/host*/scan; do
                [ -w "$scan" ] || continue
                timeout 3 sh -c "echo '- - -' > '$scan'" >/dev/null 2>&1
            done
            [ -n "$(usb_sd_list)" ] && break
            sleep 1
            i=$((i + 1))
        done
        rm -f "$RESCAN_PID"
    ) >/dev/null 2>&1 &
    echo $! > "$RESCAN_PID"
}

# Only USB-attached disks. a146p exposes its internal UFS LUNs as sda, sdb and
# sdc, so a plain /^sd/ match would always look like an attached stick and
# would defeat the rescan retries. USB disks live below the MediaTek USB glue
# device (or at least below a usbN root hub).
usb_sd_list() {
    for disk in /sys/block/sd*; do
        [ -e "$disk" ] || continue
        case "$(readlink -f "$disk" 2>/dev/null)" in
            *"/mt_usb/"*|*"/usb"*) printf ' %s' "${disk##*/}" ;;
        esac
    done
}

# Same sequence as `usb_role.sh host`: host role, then a fresh 5 V edge so an
# already-powered stick re-signals connect, then a SCSI rescan.
host_mode() {
    [ -w "$CMODE" ] || return 1
    echo 2 > "$CMODE" 2>/dev/null || return 1
    set_vbus 0
    set_vbus 1
    # Give the host controller a moment to see the edge. The scan runs in the
    # background, so a bad device cannot stall this service.
    sleep 1
    rescan_bg
    log "host: cmode=$(cat "$CMODE" 2>/dev/null) vbus=$(read_vbus) usb:$(usb_sd_list)"
}

device_mode() {
    [ -w "$CMODE" ] || return 1
    echo 3 > "$CMODE" 2>/dev/null || return 1
    log "device: cmode=$(cat "$CMODE" 2>/dev/null) vbus=$(read_vbus)"
}

# After switching, re-read the cable state. If it changed while we were busy,
# apply the opposite role instead of leaving host on with no device (or device
# on with an attached OTG adapter).
settle() {
    last=$(read_vbus)
    if [ "$last" = "0" ] && [ "$(cat "$CMODE" 2>/dev/null)" = "2" ]; then
        device_mode
        last=$(read_vbus)
    elif [ "$last" = "1" ] && [ "$(cat "$CMODE" 2>/dev/null)" != "2" ]; then
        host_mode
        last=$(read_vbus)
    fi
}

# Wait for the kernel to create the nodes. The Type-C controller may attach a
# stick a couple of seconds after usb_restrict.sh has run, so a late start is
# normal and handled by the initial sync below.
i=0
while [ "$i" -lt 30 ]; do
    if [ -w "$CMODE" ] && vbus_node >/dev/null; then
        break
    fi
    sleep 1
    i=$((i + 1))
done

# The module is loaded early, but do not idle forever if init was very fast.
i=0
while [ "$i" -lt 10 ] && [ ! -r "$RESTRICT" ]; do
    sleep 1
    i=$((i + 1))
done

if [ "$(cat "$RESTRICT" 2>/dev/null)" != "1" ]; then
    log "started: usb_restrict is not 1, kernel role switching is left alone"
    # Keep the service alive: init would restart a non-oneshot service that
    # exits immediately, and there is nothing to do on these units.
    while true; do
        sleep 3600
    done
fi

last=$(read_vbus)
log "started: cmode=$(cat "$CMODE" 2>/dev/null) vbus=$last usb_restrict=1"

# A stick may already be attached and powered before this service starts.
if [ "$last" = "1" ] && [ "$(cat "$CMODE" 2>/dev/null)" != "2" ]; then
    host_mode
    settle
fi

while true; do
    sleep 1
    cur=$(read_vbus)
    [ "$cur" = "$last" ] && continue
    last=$cur
    case "$cur" in
        1)
            host_mode
            settle
            ;;
        0)
            # Leave a manual `usb_role.sh auto` (cmode=1) alone.
            if [ "$(cat "$CMODE" 2>/dev/null)" = "2" ]; then
                device_mode
                settle
            fi
            ;;
        *)
            log "unexpected vbus value '$cur'"
            ;;
    esac
done
