#!/bin/bash
# Pull every host's snapshots into tank/fleet, then prune. Runs hourly from User Scripts on Unraid.
cd "$(dirname "$0")" || exit 1
exec 9>/var/lock/fleet-backup
flock -n 9 || exit 0   # the last run is still going

# every folder in the repo's hosts/ is a host; if GitHub can't be reached, use the last list
curl -fsS --max-time 30 https://api.github.com/repos/peltierco-com/dotfiles/contents/hosts |
  jq -r '.[] | select(.type == "dir").name' > hosts.new
if [ -s hosts.new ]; then mv hosts.new hosts; fi

stale=
while read -r name; do
  dst=tank/fleet/$name
  zfs list "$dst" >/dev/null 2>&1 || zfs create -o canmount=off "$dst"
  # a host that is off just fails here; the age check below decides when that matters
  syncoid --recursive --skip-parent '--exclude-datasets=^rpool/(nix|reserved)$' \
    --no-sync-snap --no-rollback --no-privilege-elevation --compress=none --sendoptions="L c" \
    --sshkey="$PWD/key" --sshoption=UserKnownHostsFile="$PWD/known_hosts" \
    --sshoption=StrictHostKeyChecking=accept-new --sshoption=BatchMode=yes \
    --sshoption=ConnectTimeout=10 --sshoption=ServerAliveInterval=15 \
    "syncoid@$name:rpool" "$dst" </dev/null
  for d in root var home; do
    last=$(zfs list -Hp -d 1 -t snapshot -o creation -s creation "$dst/$d" 2>/dev/null | tail -1)
    (( $(date +%s) - ${last:-0} < 3 * 86400 )) || stale+=" $name/$d"
  done
done < hosts

cp /etc/sanoid/sanoid.defaults.conf .   # sanoid wants it next to our config
sanoid --configdir="$PWD" --prune-snapshots

# one alert a day, at 9 AM
if [ -n "$stale" ] && [ "$(date +%H)" = 09 ]; then
  /usr/local/emhttp/webGui/scripts/notify -i warning -e "Fleet backup" -s "Backups are over 3 days old" -d "Check:$stale"
fi
