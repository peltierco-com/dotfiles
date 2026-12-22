# dotfiles

NixOS fleet: one flake declares every host. See the fleet plan for the full design.

```
flake.nix          hosts are discovered from hosts/<name>/
admin-keys.nix     SSH keys for admin and root on every host
installer.nix      nix build .#installer -> ISO for physical machines
disko/             zfs.nix (cloud, servers), luks-ext4.nix (workstations)
modules/common.nix level 1: every host
modules/profiles/  level 2: cloud, server, workstation (one per host)
modules/services/  level 3: fleet.services.<name>.enable
hosts/<name>/      default.nix, age.pub, facter.json, secrets.yaml
keys/              admin.pub, recovery.pub (age public keys)
scripts/install.sh nix run .#install -- <name> <ip>
scripts/sops-sync.sh nix run .#sops-sync: regenerate .sops.yaml, re-encrypt
scripts/deploy.sh  nix run .#deploy -- [-b <branch>] [switch|boot|test] all|<name>...
scripts/status.sh  nix run .#status: which commit each host runs
.sops.yaml         who can decrypt what (generated; don't edit)
nas/               Attic compose stack for the NAS, Tailscale policy
.github/           build (every host, then deploy), weekly flake.lock PR, Dependabot
```

## One-time setup

1. Put your SSH public key in `admin-keys.nix`.
2. Create the admin and recovery age keys, and put their public keys in `keys/admin.pub` and `keys/recovery.pub`:
   ```sh
   nix shell nixpkgs#age -c age-keygen -o admin.txt      # save in your password manager
   nix shell nixpkgs#age -c age-keygen -o recovery.txt   # keep offline, e.g. on paper
   ```
   Then delete the local files and run `nix run .#sops-sync`. To edit secrets, point sops at the admin key with `SOPS_AGE_KEY_FILE`.
3. Set up [pass](https://www.passwordstore.org/), where the install script keeps host SSH keys and LUKS passphrases:
   ```sh
   nix shell nixpkgs#gnupg nixpkgs#pass
   gpg --quick-generate-key "Your Name <you@example.com>"   # skip if you have a GPG key
   pass init you@example.com
   ```
4. `nix flake lock` and commit `flake.lock`.
5. In the repo's security settings, turn on secret scanning and push protection.

## Binary cache (Attic on the NAS)

1. Tailscale admin console:
   - Access controls: merge in `nas/tailscale-policy.hujson` (`attic` is `ATTIC_IP`).
   - Trust credentials: an OAuth client for CI (scope Auth Keys, write, tag `tag:ci`).
2. On the NAS, copy `nas/attic/` to `/mnt/user/appdata/attic` (on the SSD cache pool), copy
   `.env.example` to `.env` and fill it in, then start the stack with Compose Manager.
   The subnet router must advertise the macvlan subnet.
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
   attic login fleet http://192.168.64.50:8080 <admin token>
   attic cache create fleet
   attic cache configure fleet --public   # pull without a token; LAN and tailnet only
   attic cache info fleet                 # prints the public key
   ```
5. Put the public key in `modules/common.nix`. In the repo's Actions settings, add secrets
   `TS_OAUTH_CLIENT_ID`, `TS_OAUTH_SECRET`, `ATTIC_TOKEN` (the ci token) and the variable
   `ATTIC_PUBLIC_KEY`.

Builds on main now push every host to the cache.

## Deploys

A merged PR is built by CI, pushed to the cache, and only then does the `deploy` branch move. Never push to
`deploy` by hand. Then deploy it:

```sh
nix run .#deploy -- all                  # every host, from GitHub's deploy branch
nix run .#deploy -- -b testing all       # every host, from another GitHub branch
nix run .#deploy -- hp800 dell3420       # these hosts, from this checkout
nix run .#deploy -- -b deploy hp800      # these hosts, from a GitHub branch
nix run .#deploy -- boot dell3420        # activate at next reboot
nix run .#deploy -- test hp800           # activate without a boot entry; a reboot undoes it
```

Every host needs `all`, so a bare `nix run .#deploy` does nothing, and it always comes from GitHub, never from your checkout. Each host builds its own system over SSH
as `root@<name>`, so it copies from the cache instead of from your machine; a commit CI hasn't built still works, it
just builds on the host. Hosts that are off or unreachable are listed at the end; deploy them later. To roll back,
`git revert` on main and deploy once CI moves `deploy`, or pick an older boot entry.

One-time setup:

1. A host installed before this change still runs comin and refuses root. Once this is on main and built, switch it
   once from the host: `ssh <name> sudo nixos-rebuild switch --flake github:peltierco-com/dotfiles/deploy#<name>`.
2. Create a private GitHub App under your account, no webhook, with read and write access to Contents and Pull
   requests only. Install it on `dotfiles` only. Save its Client ID as the Actions variable `APP_CLIENT_ID`
   and a private key as the Actions secret `APP_PRIVATE_KEY`. The weekly flake.lock PR uses it, because a PR
   opened with the default token wouldn't run CI. CI also uses it to push `deploy`.
3. Add `TS_OAUTH_CLIENT_ID` and `TS_OAUTH_SECRET` to the repo's Dependabot secrets too, since Dependabot PRs
   can't read Actions secrets.
4. Branch rules (Settings, Rules): `main` requires a PR and the `build` check, and blocks force pushes and
   deletion. `deploy` blocks force pushes, deletion and all updates, with the App as its only bypass; CI
   pushes `deploy` with the App's token.

## Adding a host

Create `hosts/<name>/default.nix`:

```nix
{
  imports = [ ../../modules/profiles/server.nix ];   # exactly one profile
  fleet.disk.device = "/dev/disk/by-id/...";         # from `ls -l /dev/disk/by-id/`
  system.stateVersion = "26.11";                     # release at install; never change
}
```

Boot the target: physical machines from the installer ISO (`nix build .#installer`), cloud servers in their
provider's rescue system. Then run `nix run .#install -- <name> <ip>` (see the plan). It saves the host's age key in
`hosts/<name>/age.pub`, regenerates `.sops.yaml` and re-encrypts the secrets, so open a PR with `hosts/<name>/`,
`.sops.yaml` and `secrets/` afterwards. Add a `Host <name>` entry with its IP to `~/.ssh/config` (`User admin`), so
`ssh <name>`, `nix run .#deploy` and `nix run .#status` reach it.

Install the physical servers first, then the cloud servers, then the workstations.

### Admin password

admin's password, for GDM and `sudo` on every host, is the hash in `secrets/common.yaml`. To change it:

```sh
nix shell nixpkgs#mkpasswd -c mkpasswd -m yescrypt         # prints the hash
SOPS_AGE_KEY_FILE=admin.txt sops secrets/common.yaml       # admin-password: <hash>
```

### Cloud servers (Hetzner Cloud)

Once, before the first one:

1. Tailscale admin console, Trust credentials: an OAuth client with scope Auth Keys (write) and tag `tag:cloud`.
   Make sure your access policy has the `tag:cloud` lines from `nas/tailscale-policy.hujson`.
2. Store its secret: `SOPS_AGE_KEY_FILE=admin.txt sops secrets/cloud.yaml`, with `tailscale-oauth: tskey-client-...`.
   Commit it; the install script adds each cloud host as a recipient.

Per server: create an x86 VM (CI only builds x86_64), Debian image, with your SSH key. In the console,
enable Rescue (linux64) and reboot, then use `profiles/cloud.nix` and the disk from
`ssh root@<ip> ls -l /dev/disk/by-id/` (`scsi-0QEMU_QEMU_HARDDISK_...`), and install as above.

### Workstations

The install script asks for the disk passphrase, stores it in pass as `fleet/<name>/luks` and passes it to disko.
You type it at each boot. A replacement reuses the stored one.

## Replacing a host

Same name, new machine or disk: boot it as for a new host and run `nix run .#install -- <name> <ip>`. The script
restores the host's SSH key from pass, so its secrets decrypt with no re-encryption. Commit the new `facter.json`.
Data in `/var/lib` is not carried over. Rehearse this once on a server before you depend on it.

To remove a host, delete its directory and run `nix run .#sops-sync`. For a cloud server, also remove its node in the
Tailscale console. If it was compromised, rotate every secret it could read.

## Backups

hp800 pulls hourly ZFS snapshots of `/`, `/var` and `/home` from every other host on `disko/zfs.nix` into its encrypted
pool `tank`. Each source sets `fleet.services.zfs-source.address` to its fixed IP. `tank` was created by hand and is not
in disko, so reinstalling hp800 doesn't touch it. After hp800 reboots, unlock it, or pulls fail:

```sh
pass show fleet/hp800/tank | ssh root@hp800 zfs load-key tank
```

## Fleet status

`nix run .#status` shows, for each host, the commit it runs and whether it is `current` with `deploy`, `behind`,
or `dirty` (deployed from a checkout with uncommitted changes; the commit shown is the one those changes sit on).

To check that a host pulls from the cache, merge any change to it, wait for CI, then deploy it: the output should
show paths copied from `http://192.168.64.50:8080/fleet`, not built.
