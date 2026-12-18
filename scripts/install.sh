#!/usr/bin/env bash
# nix run .#install -- <name> <ip>
# Needs hosts/<name>/default.nix and a target with root SSH.
name=$1 ip=$2 host=hosts/$name
temp=$(mktemp -d); trap 'rm -rf "$temp"' EXIT
root=$temp/root; key=$root/etc/ssh/ssh_host_ed25519_key
install -d -m755 "$root/etc/ssh"
remote() { ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null "root@$ip" "$@"; }

# 1. identity: restore it (replacement) or create and store it (new host)
if [ ! -f "${PASSWORD_STORE_DIR:-$HOME/.password-store}/.gpg-id" ]; then
  echo "pass is not set up. Run: pass init <your-gpg-key-id>" >&2
  exit 1
fi
if pass show "fleet/$name/ssh_host_key" > "$key" 2>/dev/null; then
  chmod 600 "$key"; ssh-keygen -y -f "$key" > "$key.pub"
else
  rm -f "$key"   # the failed pass show left an empty file
  ssh-keygen -q -t ed25519 -N "" -C "root@$name" -f "$key"
  pass insert -m "fleet/$name/ssh_host_key" < "$key" > /dev/null
fi

# 2. secrets: the host must be able to decrypt on first boot
age=$(ssh-to-age < "$key.pub")
if ! grep -q "$age" .sops.yaml; then
  echo "Add $age to .sops.yaml as &$name and to its creation rules, then run this again." >&2
  exit 1
fi
for f in secrets/*.yaml "$host/secrets.yaml"; do
  if [ -f "$f" ]; then sops updatekeys -y "$f"; fi
done

# 3. hardware: boot the NixOS installer in RAM if needed, then scan
nixos-anywhere --phases kexec --target-host "root@$ip"
remote nix --extra-experimental-features 'nix-command flakes' run nixpkgs#nixos-facter > "$host/facter.json"
git add "$host" .sops.yaml secrets   # flakes only see tracked files

# 4. install, with the laptop LUKS passphrase if one is stored
args=()
if pass show "fleet/$name/luks" > "$temp/luks" 2>/dev/null; then
  args=(--disk-encryption-keys /tmp/secret.key "$temp/luks")
fi
nixos-anywhere --flake ".#$name" --target-host "root@$ip" --extra-files "$root" "${args[@]}"
echo "Installed $name. Commit and push $host, .sops.yaml and secrets/."
