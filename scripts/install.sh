#!/usr/bin/env bash
# nix run .#install -- <name> <ip>
# Needs hosts/<name>/default.nix and a target with root SSH.
name=$1 ip=$2 host=hosts/$name
temp=$(mktemp -d); trap 'rm -rf "$temp"' EXIT
root=$temp/root; key=$root/etc/ssh/ssh_host_ed25519_key
install -d -m755 "$root/etc/ssh"
remote() { ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "root@$ip" "$@"; }
if [ ! -f "$host/default.nix" ]; then
  echo "Create $host/default.nix first (see Adding a host in the README)." >&2
  exit 1
fi
git add "$host"   # flakes only see tracked files, and the kexec phase already evaluates the host

# 1. identity: restore it (replacement) or create and store it (new host)
store=${PASSWORD_STORE_DIR:-$HOME/.password-store}
if [ ! -f "$store/.gpg-id" ]; then
  echo "pass is not set up. Run: pass init <your-gpg-key-id>" >&2
  exit 1
fi
if [ -f "$store/fleet/$name/ssh_host_key.gpg" ]; then
  pass show "fleet/$name/ssh_host_key" > "$key"   # fails here if gpg can't decrypt
  chmod 600 "$key"; ssh-keygen -y -f "$key" > "$key.pub"
else
  ssh-keygen -q -t ed25519 -N "" -C "root@$name" -f "$key"
  pass insert -m "fleet/$name/ssh_host_key" < "$key" > /dev/null
fi
# LUKS hosts: ask for the disk passphrase now, unless one is stored (replacement)
luks=$(nix eval ".#nixosConfigurations.$name.config.boot.initrd.luks.devices" --apply 'd: d != {}')
if [ "$luks" = true ] && [ ! -f "$store/fleet/$name/luks.gpg" ]; then
  echo "Set the disk passphrase for $name (typed at each boot)."
  pass insert "fleet/$name/luks" || exit 1
fi

# 2. secrets: record the host's age key, regenerate .sops.yaml, re-encrypt
ssh-to-age < "$key.pub" > "$host/age.pub"
bash scripts/sops-sync.sh

# 3. hardware: boot the NixOS installer in RAM if needed, then scan
nixos-anywhere --flake ".#$name" --phases kexec --target-host "root@$ip"   # --flake is required, but nothing is built
# one string: ssh joins its arguments, so the remote shell would split 'nix-command flakes'
remote "nix --extra-experimental-features 'nix-command flakes' run nixpkgs#nixos-facter" > "$host/facter.json"
git add "$host" .sops.yaml   # flakes only see tracked files
if [ -d secrets ]; then git add secrets; fi

# 4. install, with the LUKS passphrase
args=()
if [ "$luks" = true ]; then
  pass show "fleet/$name/luks" > "$temp/luks"
  args=(--disk-encryption-keys /tmp/secret.key "$temp/luks")
fi
nixos-anywhere --flake ".#$name" --target-host "root@$ip" --extra-files "$root" "${args[@]}"
echo "Installed $name. Commit and push $host, .sops.yaml and secrets/."
