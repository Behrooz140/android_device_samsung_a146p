#!/system/bin/sh
# Switch the musb controller role and the OTG 5 V boost on demand (a146p).
#
#   usb_role.sh device   -> cmode 3: peripheral, adb/MTP work, no OTG VBUS
#   usb_role.sh host     -> cmode 2: host, OTG devices get 5 V, adb drops
#   usb_role.sh auto     -> cmode 1: let the Type-C/PD stack choose
#   usb_role.sh          -> print the current cmode
#
# Why this needs two writes:
#   cmode only calls the MUSB role switch. On this board the MUSB node has no
#   vbus-supply ("supply vbus not found, using dummy regulator"), so the real
#   5 V boost (the MT6360 charger's usb-otg-vbus regulator) stays off and an
#   OTG stick is never powered/enumerated. extcon-mtk-usb owns that regulator
#   and exposes it as vbus_switch, independently of usb_notify_layer's
#   usb_restrict=1. Writing 1 there enables the boost.
#
#   The musb glue platform device is renamed to "mt_usb" by musb_hdrc.ko, but
#   the UDC class name stays "musb-hdrc", so the cmode path is unchanged.
#
# This is intentionally temporary: usb_restrict.sh forces device mode on every
# boot when usb_notify_layer.usb_restrict=1, so a reboot always brings adb
# back. No setting is persisted.
#
# TWRP's Mount page calls this script through the "usbrole" GUI action
# (patch 0023), so the same host/device switch is available without a terminal.
CMODE=/sys/class/udc/musb-hdrc/device/cmode
# The DT node is /extcon_usb on a146p. The class symlink is a fallback in case
# the extcon device is registered under a different name.
VBUS_LIST="/sys/devices/platform/extcon_usb/vbus_switch /sys/class/extcon/extcon0/device/vbus_switch"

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

set_vbus() {
    node=$(vbus_node)
    if [ -z "$node" ]; then
        echo "usb_role: no writable vbus_switch node" >&2
        return 1
    fi
    if echo "$1" > "$node" 2>/dev/null; then
        echo "usb_role: vbus=$1 via $node"
    else
        echo "usb_role: vbus=$1 write failed via $node" >&2
        return 1
    fi
}

# One compact line for recovery.log so the next report shows whether the
# regulator actually turned on and whether a USB disk appeared. Only disks
# below the MediaTek USB glue device are reported: a146p's internal UFS LUNs
# are sda/sdb/sdc and must not be mistaken for an OTG stick.
usb_sd_list() {
    for disk in /sys/block/sd*; do
        [ -e "$disk" ] || continue
        case "$(readlink -f "$disk" 2>/dev/null)" in
            *"/mt_usb/"*|*"/usb"*) printf ' %s' "${disk##*/}" ;;
        esac
    done
}

usb_summary() {
    node=$(vbus_node)
    vbus_state="?"
    [ -n "$node" ] && vbus_state=$(cat "$node" 2>/dev/null)
    echo "usb_role: cmode=$(cat "$CMODE" 2>/dev/null) vbus=$vbus_state"
    echo "usb_role: usb disks:$(usb_sd_list)"
}

has_sd() {
    [ -n "$(usb_sd_list)" ]
}

rescan_scsi() {
    for scan in /sys/class/scsi_host/host*/scan; do
        [ -w "$scan" ] || continue
        echo "- - -" > "$scan" 2>/dev/null
    done
}

case "${1:-}" in
    "")
        cat "$CMODE" 2>/dev/null || exit 1
        exit 0
        ;;
    device|3) role=3 ;;
    host|2)   role=2 ;;
    auto|1)   role=1 ;;
    *)
        echo "usage: $0 [device|host|auto]" >&2
        exit 2
        ;;
esac

[ -w "$CMODE" ] || {
    echo "usb_role: $CMODE is not writable" >&2
    exit 1
}

if [ "$role" = "2" ]; then
    # Host first, then power: never source 5 V while still a peripheral.
    echo 2 > "$CMODE" || exit 1
    # Force the state machine even if vbus_on is already (stale) 1.
    set_vbus 0
    set_vbus 1
    # Give the host controller time to see an already-plugged stick, then
    # rescan once in case the port was already powered when the role changed.
    sleep 1
    rescan_scsi
    i=0
    while [ "$i" -lt 3 ] && ! has_sd; do
        sleep 1
        i=$((i + 1))
    done
elif [ "$role" = "1" ]; then
    set_vbus 0
    echo 1 > "$CMODE" || exit 1
else
    # Device first powers the port down, then returns MUSB to peripheral.
    set_vbus 0
    echo 3 > "$CMODE" || exit 1
fi

echo "usb_role: cmode=$role"
usb_summary
exit 0
