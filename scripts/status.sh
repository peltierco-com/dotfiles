#!/usr/bin/env bash
# nix run .#status
# Each host's running commit, against main. Reaches hosts as root@<name>.
main=$(git ls-remote https://github.com/peltierco-com/dotfiles.git refs/heads/main | cut -f1)
echo "main is at ${main:0:8}"
for d in hosts/*/; do
  name=$(basename "$d")
  if ! rev=$(ssh -o BatchMode=yes -o ConnectTimeout=5 "root@$name" nixos-version --configuration-revision 2>/dev/null); then
    printf '%-12s unreachable\n' "$name"; continue
  fi
  if [ "$rev" = "$main" ]; then state=current; else state=behind; fi
  printf '%-12s %-8s %s\n' "$name" "${rev:0:8}" "$state"
done
