#!/usr/bin/env bash
# nix run .#status
# Each host's deployed commit, against the deploy branch. Reaches hosts as admin@<name>.
deploy=$(git ls-remote https://github.com/peltierco-com/dotfiles.git refs/heads/deploy | cut -f1)
echo "deploy is at ${deploy:0:8}"
for d in hosts/*/; do
  name=$(basename "$d")
  if ! json=$(ssh -o BatchMode=yes -o ConnectTimeout=5 "admin@$name" comin status --json 2>/dev/null); then
    printf '%-12s unreachable\n' "$name"; continue
  fi
  read -r commit status < <(jq -r '.deployer.deployment | "\(.generation.source.git.selected_commit_id) \(.status)"' <<< "$json")
  if [ "$commit" = "$deploy" ]; then state=current; else state=behind; fi
  printf '%-12s %-8s %-8s %s\n' "$name" "${commit:0:8}" "$status" "$state"
done
