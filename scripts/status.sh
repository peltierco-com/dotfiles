#!/usr/bin/env bash
# nix run .#status
# Each host's running commit, against the deploy branch. Reaches hosts as root@<name>.
top=$(git rev-parse --show-toplevel); cd "$top"
git fetch -q https://github.com/peltierco-com/fleet.git refs/heads/deploy   # its history tells behind from diverged
deploy=$(git rev-parse FETCH_HEAD)
echo "deploy is at ${deploy:0:8}"
for d in hosts/*/; do
  name=$(basename "$d")
  if ! rev=$(ssh -o BatchMode=yes -o ConnectTimeout=5 "root@$name" nixos-version --configuration-revision 2>/dev/null); then
    printf '%-12s unreachable\n' "$name"; continue
  fi
  case $rev in
    "$deploy") state=current ;;
    *-dirty) state="dirty (deployed with uncommitted changes)" ;;
    *) if git merge-base --is-ancestor "$rev" "$deploy" 2>/dev/null; then state=behind; else state="not on deploy"; fi ;;
  esac
  printf '%-12s %-8s %s\n' "$name" "${rev:0:8}" "$state"
done
