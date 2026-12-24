#!/usr/bin/env bash
# nix run .#install -- <name> <ip>
# Needs hosts/<name>/default.nix, a target with root SSH and a Bitwarden login (bw login).
# Bitwarden holds sops-age-admin, fleet/<name>/ssh_host_key and fleet/<name>/luks, all secure notes.
if [ $# -ne 2 ]; then echo "usage: install <name> <ip>" >&2; exit 1; fi
name=$1 ip=$2 host=hosts/$name
top=$(git rev-parse --show-toplevel); cd "$top"   # paths below are relative to the repo
temp=$(mktemp -d); trap 'rm -rf "$temp"' EXIT
root=$temp/root; key=$root/etc/ssh/ssh_host_ed25519_key
install -d -m755 "$root/etc/ssh"
remote() { ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "root@$ip" "$@"; }
if [ ! -f "$host/default.nix" ]; then
  echo "Create $host/default.nix first (see Adding a host in the README)." >&2
  exit 1
fi
read -r -p "This erases $name's disk at $ip. Type $name to continue: " answer
if [ "$answer" != "$name" ]; then echo "Cancelled." >&2; exit 1; fi

# Bitwarden: unlock unless BW_SESSION already does
status=$(bw status | jq -r .status)
if [ "$status" = unauthenticated ]; then echo "Bitwarden is not logged in. Run: bw login" >&2; exit 1; fi
if [ "$status" != unlocked ]; then
  BW_SESSION=$(bw unlock --raw)   # asks for the master password
  export BW_SESSION
fi
bw sync > /dev/null   # a stale vault could hide an existing key
# print an item's notes, or nothing if there is no such item; any other problem is an error
lookup() {
  bw list items --search "$1" | jq -r --arg name "$1" '[.[] | select(.name == $name)]
    | if length > 1 then error("several Bitwarden items are named \($name)")
      elif length == 0 then empty
      elif (.[0].notes // "") == "" then error("Bitwarden item \($name) has no notes")
      else .[0].notes end'
}
# save stdin as a secure note
save() {
  jq -Rs --arg name "$1" '{type: 2, name: $name, notes: ., secureNote: {type: 0}}' |
    bw encode | bw create item > /dev/null
}
admin=$(lookup sops-age-admin)
if [ -z "$admin" ]; then echo "No Bitwarden item named sops-age-admin." >&2; exit 1; fi

git add "$host"   # flakes only see tracked files, and the kexec phase already evaluates the host

# 1. identity: restore it (replacement) or create and store it (new host)
stored=$(lookup "fleet/$name/ssh_host_key")
if [ -n "$stored" ]; then
  (umask 077; printf '%s\n' "$stored" > "$key")
  ssh-keygen -y -f "$key" > "$key.pub"
  if [ -f "$host/age.pub" ] && [ "$(ssh-to-age < "$key.pub")" != "$(cat "$host/age.pub")" ]; then
    echo "fleet/$name/ssh_host_key in Bitwarden doesn't match $host/age.pub." >&2
    exit 1
  fi
elif [ -f "$host/age.pub" ]; then
  echo "$host/age.pub exists, but Bitwarden has no fleet/$name/ssh_host_key." >&2
  echo "Add the key, or delete $host/age.pub to give $name a new identity." >&2
  exit 1
else
  ssh-keygen -q -t ed25519 -N "" -C "root@$name" -f "$key"
  save "fleet/$name/ssh_host_key" < "$key"
fi
# LUKS hosts: ask for the disk passphrase now, unless one is stored (replacement)
luks=$(nix eval ".#nixosConfigurations.$name.config.boot.initrd.luks.devices" --apply 'd: d != {}')
if [ "$luks" = true ]; then
  passphrase=$(lookup "fleet/$name/luks")
  if [ -z "$passphrase" ]; then
    read -rs -p "Set the disk passphrase for $name (typed at each boot): " passphrase; echo
    read -rs -p "Again: " again; echo
    if [ -z "$passphrase" ] || [ "$passphrase" != "$again" ]; then
      echo "Passphrases are empty or don't match." >&2; exit 1
    fi
    printf %s "$passphrase" | save "fleet/$name/luks"
  fi
  (umask 077; printf %s "$passphrase" > "$temp/luks")
fi
unset BW_SESSION   # nothing below needs the vault

# 2. secrets: record the host's age key, regenerate .sops.yaml, re-encrypt
ssh-to-age < "$key.pub" > "$host/age.pub"
SOPS_AGE_KEY=$admin bash scripts/sops-sync.sh

# 3. hardware: boot the NixOS installer in RAM if needed, then scan
nixos-anywhere --flake ".#$name" --phases kexec --target-host "root@$ip"   # --flake is required, but nothing is built
# one string: ssh joins its arguments, so the remote shell would split 'nix-command flakes'
remote "nix --extra-experimental-features 'nix-command flakes' run nixpkgs#nixos-facter" > "$temp/facter.json"
mv "$temp/facter.json" "$host/facter.json"   # only a complete scan: an empty file breaks evaluation
git add "$host" .sops.yaml   # flakes only see tracked files
if [ -d secrets ]; then git add secrets; fi

# 4. install, with the LUKS passphrase
args=()
if [ "$luks" = true ]; then
  args=(--disk-encryption-keys /tmp/secret.key "$temp/luks")
fi
nixos-anywhere --flake ".#$name" --target-host "root@$ip" --extra-files "$root" "${args[@]}"
echo "Installed $name. Commit and push $host, .sops.yaml and secrets/."
