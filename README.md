# dotfiles

NixOS fleet: one flake declares every host. See the fleet plan for the full design.

```
flake.nix          hosts are discovered from hosts/<name>/
admin-keys.nix     SSH keys for root and admin on every host and the installer
installer.nix      nix build .#installer -> ISO for physical machines
disko/             zfs.nix (cloud, servers, desktops), luks-ext4.nix (laptops)
modules/common.nix level 1: every host
modules/profiles/  level 2: cloud, server, desktop, laptop (one per host)
modules/services/  level 3: fleet.services.<name>.enable
hosts/<name>/      default.nix, facter.json, secrets.yaml
.sops.yaml         who can decrypt what
nas/               Attic compose stack for the NAS, Tailscale policy
```

## One-time setup

1. Put your SSH public key in `admin-keys.nix`.
2. Create the admin and recovery age keys, and put their public keys in `.sops.yaml`:
   ```sh
   nix shell nixpkgs#age -c age-keygen -o admin.txt      # save in your password manager
   nix shell nixpkgs#age -c age-keygen -o recovery.txt   # keep offline, e.g. on paper
   ```
   Then delete the local files. To edit secrets, point sops at the admin key with `SOPS_AGE_KEY_FILE`.
3. `nix flake lock` and commit `flake.lock`.
4. In the repo's security settings, turn on secret scanning and push protection.

## Binary cache (Attic on the NAS)

1. Tailscale admin console:
   - DNS: turn on MagicDNS and HTTPS certificates.
   - Access controls: merge in `nas/tailscale-policy.hujson`.
   - Keys: an auth key for the NAS (tags `tag:attic`, pre-approved, not reusable).
   - Trust credentials: an OAuth client for CI (scope Auth Keys, write, tag `tag:ci`).
2. On the NAS, copy `nas/attic/` to `/mnt/user/appdata/attic` (on the SSD cache pool), copy
   `.env.example` to `.env` and fill it in, put your tailnet name in `data/server.toml`, then
   start the stack with Compose Manager. Point a LAN DNS record `attic.lan` at `ATTIC_IP`.
3. Mint tokens on the NAS, in `/mnt/user/appdata/attic`:
   ```sh
   atticadm() { docker compose exec attic atticadm -f /data/server.toml "$@"; }
   atticadm make-token --sub admin --validity '1 year' --pull '*' --push '*' \
     --create-cache '*' --configure-cache '*' --configure-cache-retention '*' --destroy-cache '*' --delete '*'
   atticadm make-token --sub ci --validity '1 year' --pull fleet --push fleet   # renew before it expires
   ```
4. Create the cache from any LAN machine:
   ```sh
   nix shell nixpkgs#attic-client
   attic login fleet http://attic.lan:8080 <admin token>
   attic cache create fleet
   attic cache configure fleet --public   # pull without a token; LAN and tailnet only
   attic cache info fleet                 # prints the public key
   ```
5. Put the public key in `modules/common.nix`. In the repo's Actions settings, add secrets
   `TS_OAUTH_CLIENT_ID`, `TS_OAUTH_SECRET`, `ATTIC_TOKEN` (the ci token) and variables
   `ATTIC_URL` (`https://attic.<tailnet>.ts.net`) and `ATTIC_PUBLIC_KEY`.

Builds on main now push every host to the cache.

## Adding a host

Create `hosts/<name>/default.nix`:

```nix
{
  imports = [ ../../modules/profiles/server.nix ];   # exactly one profile
  fleet.disk.device = "/dev/disk/by-id/...";         # from `ls -l /dev/disk/by-id/`
  system.stateVersion = "26.11";                     # release at install; never change
}
```

Boot the target from the installer ISO (`nix build .#installer`) or a rescue system, then:

```sh
name=<name> ip=<target ip>
ssh root@$ip ls -l /dev/disk/by-id/                      # boot disk for default.nix
mkdir -p hosts/$name
ssh root@$ip nix --extra-experimental-features 'nix-command flakes' \
  run nixpkgs#nixos-facter > hosts/$name/facter.json
git add hosts/$name                                     # flakes only see tracked files

# host identity: save the private key in your password manager
temp=$(mktemp -d); install -d -m755 "$temp/etc/ssh"
ssh-keygen -q -t ed25519 -N "" -C "root@$name" -f "$temp/etc/ssh/ssh_host_ed25519_key"
nix shell nixpkgs#ssh-to-age -c ssh-to-age < "$temp/etc/ssh/ssh_host_ed25519_key.pub"   # for .sops.yaml

nix run github:nix-community/nixos-anywhere -- --flake .#$name --target-host root@$ip --extra-files "$temp"
```

Commit and push. Delete `hosts/placeholder` once a real host exists. To check that the host pulls
from the cache, merge any change to it, wait for CI, then run
`ssh root@<ip> nixos-rebuild boot --flake github:peltierco-com/dotfiles#<name>`: new paths should be
copied from `http://attic.lan:8080/fleet`, not built.
