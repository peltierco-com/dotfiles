#!/usr/bin/env bash
# nix run .#status
# Each host's running commit, against the deploy branch. Reaches hosts as root@<name>.
deploy=$(git ls-remote https://github.com/peltierco-com/dotfiles.git refs/heads/deploy | cut -f1)
echo "deploy is at ${deploy:0:8}"
for d in hosts/*/; do
  name=$(basename "$d")
  if ! rev=$(ssh -o BatchMode=yes -o ConnectTimeout=5 "root@$name" nixos-version --configuration-revision 2>/dev/null); then
    printf '%-12s unreachable\n' "$name"; continue
  fi
  case $rev in
    "$deploy") state=current ;;
    *-dirty) state="dirty (deployed with uncommitted changes)" ;;
    *) state=behind ;;
  esac
  printf '%-12s %-8s %s\n' "$name" "${rev:0:8}" "$state"
done
ssh root@hp800 sanoid --monitor-snapshots || true   # late snapshots; normal after a workstation has been off
