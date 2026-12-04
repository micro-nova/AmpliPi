# Per-unit identity that must never ship in a captured slot image - shared by capture_disk_image
# (progenitor) and make_images (golden slot) so both strip exactly the same things. Operates on a
# mounted root partition only; /data and the other slot are each caller's own business.
# Run as root. Not meant to be executed directly - source it, or send it ahead of a call over ssh.

# Relative to the slot's root. Everything scrub_slot touches, so a backup can restore it exactly.
SCRUB_SLOT_PATHS=(
  etc/shadow                       # pi hash -> '!': locked, nothing to crack offline; first boot sets it
  home/pi/.ssh/authorized_keys     # whoever holds the key would get passwordless SSH on every unit
  var/lib/support_tunnel/device.db # support tunnel registration, incl. WireGuard private keys
  etc/wireguard                    # support tunnel WireGuard configs
  var/log/journal                  # persisted journal; removing it also restores volatile-only logging
)

# scrub_slot ROOT [BACKUP_DIR] - with BACKUP_DIR, saves the originals there first for restore_slot.
scrub_slot() {
  local root=$1 bak=${2:-} p
  if [[ -n "$bak" ]]; then
    for p in "${SCRUB_SLOT_PATHS[@]}"; do
      if [[ -e "$root/$p" ]]; then (cd "$root" && cp -a --parents "$p" "$bak/"); fi
    done
  fi
  sed -i 's/^pi:[^:]*:/pi:!:/' "$root/etc/shadow"
  rm -f "$root/home/pi/.ssh/authorized_keys" "$root/var/lib/support_tunnel/device.db"
  rm -f "$root"/etc/wireguard/*
  rm -rf "$root/var/log/journal"
}

# restore_slot ROOT BACKUP_DIR - puts back everything scrub_slot saved.
restore_slot() {
  cp -a "$2/." "$1/"
}
