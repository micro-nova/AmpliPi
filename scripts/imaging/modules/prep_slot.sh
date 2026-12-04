# Drops re-fetchable build leftovers from a freshly deployed slot before it's captured - shared by
# make_golden_release and make_progenitor so both images get the same cleanup. Runs on $target
# over ssh while the slot being captured is the one booted. Nothing removed here is needed at
# runtime; no apt autoremove, since source-built components depend on libraries apt can't see.
# Not meant to be executed directly - source it and call prep_slot.

prep_slot() {
  echo "Removing build leftovers (apt cache/lists, logs, temp files, Python caches) from the slot..."
  ssh "$target" 'sudo bash -s' <<'EOF'
apt-get clean
rm -rf /var/lib/apt/lists/*
journalctl --rotate && journalctl --vacuum-size=1M
find /var/log -type f \( -name "*.log" -o -name "*.log.*" \) -delete 2>/dev/null
rm -rf /tmp/* /var/tmp/* /var/lib/systemd/coredump/*
find /home/pi/amplipi-dev/venv -name __pycache__ -type d -prune -exec rm -rf {} + 2>/dev/null
rm -rf /home/pi/.cache/* /root/.cache/*
true
EOF
}
