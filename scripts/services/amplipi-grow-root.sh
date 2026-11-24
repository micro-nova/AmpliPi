#!/usr/bin/env bash
# Grows the active root filesystem to fill its full partition - a no-op once already full size.
# Needed because the progenitor/golden image pipeline ships root partitions shrunk to their
# minimum footprint to cut flashing time (scripts/imaging/modules/shrink_root.sh); growing happens
# here, on the unit's own first real boot, rather than on whatever machine flashed it, so it never
# depends on that machine's own e2fsprogs version. Safe to run on an already-mounted root - ext4
# online grow (unlike shrink) doesn't need unmounting.
set -euo pipefail
root_dev=$(findmnt -n -o SOURCE /)
resize2fs "$root_dev"
