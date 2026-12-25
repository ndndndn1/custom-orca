#!/bin/bash
# Custom fork: activate a build from build-server.mjs in place of the server an official desktop deployed.
#   install-server.sh <build-output-dir>
set -euo pipefail
out=$(readlink -f "$1")
root="$HOME/.orca-remote"
data="$HOME/.orca"
record="$root/orcad-active.json"
backups="${CUSTOM_ORCA_BACKUPS:-$(dirname "$out")/backups}"
version=$(jq -r .fullVersion "$out/custom-build.json")
app=$(jq -r .version "$out/custom-build.json")
slot="$root/orcad-$version"
sha=$(cat "$out/orcad-$version/.runtime-node")
node="$root/runtimes/node-$sha/bin/node"
fence="$root/.orcad-activation-transaction"

[ ! -e "$fence" ] || { echo "Another activation holds $fence; try again later." >&2; exit 1; }
live=$(find /sys/fs/cgroup/user.slice/user-"$(id -u)".slice -path '*orca_ptys_*' -name cgroup.procs -exec cat {} + 2>/dev/null | wc -l)
[ "$live" -eq 0 ] || { echo "$live processes run in Orca terminals; close them first." >&2; exit 1; }

old=$(jq -r '.active // empty' "$record" 2>/dev/null || true)
if [ ! -x "$node" ]; then
  mkdir -p "$(dirname "$node")"
  install -m 755 "$out/runtimes/node-$sha/bin/node" "$node"
fi
echo "$sha  $node" | sha256sum --quiet -c
if [ "$old" != "$version" ]; then
  rm -rf "$slot.staging"
  cp -a "$out/orcad-$version" "$slot.staging"
  chmod -R go-rwx "$slot.staging"
  : > "$slot.staging/.install-complete"
  [ ! -e "$slot" ] || { echo "$slot already exists but is not active; inspect it first." >&2; rm -rf "$slot.staging"; exit 1; }
  mv -T "$slot.staging" "$slot"
fi

# The core 9999 outranks every official release, so desktops report "host newer" and keep this server.
write_record() {
  jq -n --arg v "$version" --arg a "9999.0.0+custom.$app" --arg t "$(date -u +%FT%T.%3NZ)" \
    '{schemaVersion:1,active:$v,previous:null,activatedAt:$t,snapshot:null,activeAppVersion:$a}' > "$record.tmp"
  chmod 600 "$record.tmp"
  mv -f "$record.tmp" "$record"
}
stamp=$(date +%Y%m%d-%H%M%S)
mkdir -p -m 700 "$backups"
[ ! -e "$record" ] || cp -p "$record" "$backups/orcad-active-$stamp.json"
[ ! -e "$HOME/.claude/settings.json" ] || cp -p "$HOME/.claude/settings.json" "$backups/claude-settings-$stamp.json"
write_record

if [ -n "$old" ] && [ -d "$root/orcad-$old" ]; then
  result=$(sh -c "$("$node" "$out/slot-commands.cjs" stop "$root/orcad-$old" "$old" "$data" "$fence")" | tail -1)
  echo "Stop $old: $result"
  case "$result" in STOPPED | ALREADY_EXITED | NO_PID) ;; *) echo "The old server did not stop; not starting another." >&2; exit 1 ;; esac
fi
# A connected desktop may restart the server during the copy; tar then exits 1 with the archive written.
tar -C "$HOME" --exclude='*.sock' -czf "$backups/orca-data-$stamp.tar.gz" .orca || [ $? -eq 1 ]
chmod 600 "$backups/orca-data-$stamp.tar.gz"

# A connected desktop may already have started this slot; upstream's launch lock allows only one.
sh -c "$("$node" "$out/slot-commands.cjs" launch "$slot" "$version" "$data" "$fence")" || true
for _ in $(seq 40); do
  if grep -q '"orca_server_ready"' "$slot/.orcad-readiness" 2>/dev/null; then
    jq -r 'select(.type=="orca_server_ready")|"Ready: \(.health.buildVersion) pid \(.health.pid), daemon \(.health.terminalDaemon.state)"' "$slot/.orcad-readiness"
    exit 0
  fi
  sleep 1
done
tail -20 "$slot/orcad.log" >&2
echo "The custom server did not become ready." >&2
exit 1
