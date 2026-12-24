#!/usr/bin/env bash
# nix run .#build [-- --login]
# Builds every host from this checkout and pushes the results to the Attic cache.
# If the checkout is exactly GitHub's main, then moves the deploy branch to it: nix run .#deploy deploys that commit.
# The first run logs in to the cache with the token in Bitwarden (secure note attic-build-token); --login does it again.
# Moving deploy needs push access to GitHub.
login=""
if [ "${1:-}" = --login ]; then login=1; shift; fi
if [ $# -ne 0 ]; then echo "usage: build [--login]" >&2; exit 1; fi

url=https://attic.peltierco.com
# attic keeps the login in its config file, so Bitwarden is only needed once per token (or if the URL changes)
if ! grep -qsF "endpoint = \"$url\"" "${XDG_CONFIG_HOME:-$HOME/.config}/attic/config.toml"; then login=1; fi
if [ -n "$login" ]; then
  status=$(bw status | jq -r .status)
  if [ "$status" = unauthenticated ]; then echo "Bitwarden is not logged in. Run: bw login" >&2; exit 1; fi
  if [ "$status" != unlocked ]; then
    BW_SESSION=$(bw unlock --raw)   # asks for the master password
    export BW_SESSION
  fi
  bw sync > /dev/null   # the token may be new
  token=$(bw list items --search attic-build-token |
    jq -r '[.[] | select(.name == "attic-build-token")] | if length == 1 then .[0].notes // "" else "" end')
  unset BW_SESSION   # nothing below needs the vault
  token=${token//[[:space:]]/}   # a pasted note may end in a newline
  if [ -z "$token" ]; then
    echo "Bitwarden needs exactly one secure note named attic-build-token, with the token as its notes." >&2; exit 1
  fi
  attic login fleet "$url" "$token"
  unset token
fi
if ! attic cache info fleet:fleet > /dev/null; then   # check now, not after a long build; it's public, so this doesn't test the token
  echo "Can't reach the fleet cache. Is this machine on the LAN or tailnet?" >&2; exit 1
fi
# attic pushes, with the token, to whatever address the server advertises, so don't let that be plain HTTP
api=$(curl -fsS "$url/_api/v1/cache-config/fleet" | jq -r .api_endpoint)
if [ "${api%/}" != "$url" ]; then
  echo "The cache advertises $api, not $url. Update api-endpoint in server.toml on the NAS and restart Attic." >&2; exit 1
fi
rev=$(git rev-parse HEAD)
dirty=""
if ! git diff --quiet HEAD; then dirty=1; fi

checks=.#checks.x86_64-linux
hosts=$(nix eval --json "$checks" --apply builtins.attrNames | jq -r '.[]')
if [ -z "$hosts" ]; then echo "No hosts to build." >&2; exit 1; fi
mapfile -t names <<< "$hosts"
echo "Building ${names[*]} at ${rev:0:8}${dirty:+ with uncommitted changes}"
# --keep-going: one broken host doesn't hide problems in the others
built=$(nix build --keep-going --no-link --print-out-paths --print-build-logs "${names[@]/#/$checks.}")
mapfile -t paths <<< "$built"
if ! attic push fleet:fleet "${paths[@]}"; then
  echo "Built, but not cached. If the token is wrong or expired, put a new one in Bitwarden and run: nix run .#build -- --login" >&2
  exit 1
fi

# every host built and is cached
main=$(git ls-remote origin refs/heads/main | cut -f1)
if [ -n "$dirty" ] || [ "$rev" != "$main" ]; then
  echo "Built and cached. Not moving deploy: this checkout isn't GitHub's main (${main:0:8})."
  exit 0
fi
git push origin "$rev:refs/heads/deploy"   # not forced, so it only ever moves forward
echo "deploy is at ${rev:0:8}"
