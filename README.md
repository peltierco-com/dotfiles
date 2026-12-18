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
scripts/install.sh nix run .#install -- <name> <ip>
.sops.yaml         who can decrypt what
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

## Adding a host

Create `hosts/<name>/default.nix`:

```nix
{
  imports = [ ../../modules/profiles/server.nix ];   # exactly one profile
  fleet.disk.device = "/dev/disk/by-id/...";         # from `ls -l /dev/disk/by-id/`
  system.stateVersion = "26.11";                     # release at install; never change
}
```

Then install it with `nix run .#install -- <name> <ip>` (see the plan), and delete `hosts/placeholder` once a real host exists.
