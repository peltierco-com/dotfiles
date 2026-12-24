# fleet

NixOS fleet: one flake declares every host.

```
flake.nix          hosts are discovered from hosts/<name>/
admin-keys.nix     SSH keys for admin and root on every host
installer.nix      nix build .#installer -> ISO for physical machines
disko/             zfs.nix (every host; LUKS on workstations)
modules/common.nix level 1: every host
modules/profiles/  level 2: cloud, server, workstation (one per host)
modules/services/  level 3: fleet.services.<name>.enable
hosts/<name>/      default.nix, age.pub, facter.json, secrets.yaml
archive/           retired hosts, not built; to bring one back, move its directory to hosts/
keys/              admin.pub, recovery.pub (age public keys)
scripts/install.sh nix run .#install -- <name> <ip>
scripts/sops-sync.sh nix run .#sops-sync: regenerate .sops.yaml, re-encrypt
scripts/build.sh   nix run .#build [-- --login]: build every host, push to the cache, move deploy
scripts/deploy.sh  nix run .#deploy -- [-b <branch>] [switch|boot|test] all|<name>...
scripts/status.sh  nix run .#status: which commit each host runs
.sops.yaml         who can decrypt what (generated; don't edit)
nas/               for the NAS: Attic compose stack, backup script, Tailscale policy
```

## One-time setup

1. Put your SSH public key in `admin-keys.nix`.
2. Create the admin and recovery age keys, and put their public keys in `keys/admin.pub` and `keys/recovery.pub`:
   ```sh
   nix shell nixpkgs#age -c age-keygen -o ~/admin.txt      # save in Bitwarden, see step 3
   nix shell nixpkgs#age -c age-keygen -o ~/recovery.txt   # keep offline, e.g. on paper
   ```
   Then delete the local files and run `nix run .#sops-sync`. To edit secrets, point sops at the admin key with `SOPS_AGE_KEY_FILE`.
3. Save the contents of `~/admin.txt` in Bitwarden as a secure note named `sops-age-admin`, before deleting the file, and
   log in the CLI once with `nix run nixpkgs#bitwarden-cli -- login`. The install script asks for your master password,
   reads that note, and keeps host SSH keys and LUKS passphrases in Bitwarden too.
4. `nix flake lock` and commit `flake.lock`.
5. In the repo's security settings, turn on secret scanning and push protection.

## Binary cache (Attic on the NAS)

1. Tailscale admin console, Access controls: merge in `nas/tailscale-policy.hujson` (`traefik` is the address of
   `attic.peltierco.com`).
2. On the NAS, copy `nas/attic/` to `/mnt/user/appdata/attic` (on the SSD cache pool), copy
   `.env.example` to `.env` and fill it in, then start the stack with Compose Manager.
   The subnet router must advertise the macvlan subnet. Traefik on the NAS serves Attic as `https://attic.peltierco.com`
   with a publicly trusted certificate and forwards to `http://ATTIC_IP:8080`; its config isn't in this repo.
3. Mint tokens on the NAS, in `/mnt/user/appdata/attic`:
   ```sh
   atticadm() { docker compose exec attic atticadm -f /data/server.toml "$@"; }
   atticadm make-token --sub admin --validity '1 year' --pull '*' --push '*' \
     --create-cache '*' --configure-cache '*' --configure-cache-retention '*' --destroy-cache '*' --delete '*'
   atticadm make-token --sub build --validity '1 year' --pull fleet --push fleet   # renew before it expires
   ```
4. Create the cache from any LAN machine:
   ```sh
   nix shell nixpkgs#attic-client
   attic login fleet https://attic.peltierco.com <admin token>
   attic cache create fleet
   attic cache configure fleet --public   # pull without a token; LAN and tailnet only
   attic cache info fleet                 # prints the public key
   ```
5. Put the public key in `modules/common.nix`.
6. Save the build token in Bitwarden as a secure note named `attic-build-token`. On the machine you build from, run
   `nix run .#build -- --login`: it logs in to the cache with that token, replacing the admin login from step 4 if you
   used the same machine. Attic saves the login in `~/.config/attic/config.toml`, so later builds don't ask.

When the token expires, mint a new one (step 3), update the note and run `nix run .#build -- --login` again.
A leaked token can't be revoked by itself: put a new `ATTIC_TOKEN_SECRET` in `.env`, restart the stack and mint new ones.

`nix run .#build` now pushes every host to the cache.

## Builds

Nothing builds on GitHub. `nix run .#build` builds every host from your checkout, uncommitted changes included, and
pushes the results to the cache. Run it on a branch to test it before you merge. New files must be `git add`ed first,
since flakes only see tracked files.

Run it again on main after merging: when the checkout is exactly GitHub's main, it also moves the `deploy` branch there.
It needs the LAN or tailnet, and an x86_64 Linux machine.

## Deploys

The `deploy` branch marks the last commit on main that built and is in the cache. Only `nix run .#build` should move
it; never push to it by hand. After merging a PR:

```sh
git switch main && git pull
nix run .#build                          # builds, caches, moves deploy
nix run .#deploy -- all                  # every host, from GitHub's deploy branch
nix run .#deploy -- -b testing all       # every host, from another GitHub branch
nix run .#deploy -- hp800 dell3420       # these hosts, from this checkout
nix run .#deploy -- -b deploy hp800      # these hosts, from a GitHub branch
nix run .#deploy -- boot dell3420        # activate at next reboot
nix run .#deploy -- test hp800           # activate without a boot entry; a reboot undoes it
```

If main has a commit that `deploy` hasn't moved to yet, the script warns you and deploys the older one.

To deploy every host you must say `all`, so a bare `nix run .#deploy` does nothing. `all` always comes from GitHub,
never from your checkout. Each host builds its own system over SSH as `root@<name>`, so it copies from the cache
instead of from your machine; a commit you haven't built still works, it just builds on the host. Hosts that are off or
unreachable are listed at the end; deploy them later. To roll back, `git revert` on main, build and deploy,
or pick an older boot entry.

To update nixpkgs and the other inputs, run `nix flake update`, commit `flake.lock`, run `nix run .#build` and
open a PR. If it built, merge and deploy as above. Nothing does this on a schedule.

One-time setup, branch rules (Settings, Rules): `main` requires a PR, and blocks force pushes and deletion. `deploy`
blocks force pushes and deletion, but allows updates, so `nix run .#build` can push it.

## Adding a host

Create `hosts/<name>/default.nix`:

```nix
{
  imports = [ ../../modules/profiles/server.nix ];   # exactly one profile
  fleet.disk.device = "/dev/disk/by-id/...";         # from `ls -l /dev/disk/by-id/`
  system.stateVersion = "27.05";                     # release at install; never change
}
```

Boot the target: physical machines from the installer ISO (`nix build .#installer`), cloud servers in their
provider's rescue system. Then run `nix run .#install -- <name> <ip>`. It saves the host's age key in
`hosts/<name>/age.pub`, regenerates `.sops.yaml` and re-encrypts the secrets, so open a PR with `hosts/<name>/`,
`.sops.yaml` and `secrets/` afterwards. Add a `Host <name>` entry with its IP to `~/.ssh/config` (`User admin`), so
`ssh <name>`, `nix run .#deploy` and `nix run .#status` reach it.

Install the physical servers first, then the cloud servers, then the workstations.

### Admin password

admin's password, for GDM and `sudo` on every host, is the hash in `secrets/common.yaml`. To change it:

```sh
nix shell nixpkgs#mkpasswd -c mkpasswd -m yescrypt         # prints the hash
SOPS_AGE_KEY_FILE=~/admin.txt sops secrets/common.yaml       # admin-password: <hash>
```

### Cloud servers (Hetzner Cloud)

Once, before the first one:

1. Tailscale admin console, Trust credentials: an OAuth client with scope Auth Keys (write) and tag `tag:cloud`.
   Make sure your access policy has the `tag:cloud` lines from `nas/tailscale-policy.hujson`.
2. Store its secret: `SOPS_AGE_KEY_FILE=~/admin.txt sops secrets/cloud.yaml`, with `tailscale-oauth: tskey-client-...`.
   Commit it; the install script adds each cloud host as a recipient.

Per server: create an x86 VM (only x86_64 is built), Debian image, with your SSH key. In the console,
enable Rescue (linux64) and reboot, then use `profiles/cloud.nix` and the disk from
`ssh root@<ip> ls -l /dev/disk/by-id/` (`scsi-0QEMU_QEMU_HARDDISK_...`), and install as above.

### Workstations

The install script asks for the disk passphrase, stores it in Bitwarden as `fleet/<name>/luks` and passes it to disko.
You type it at each boot. A replacement reuses the stored one.

Every workstation joins the WPA2 networks in `secrets/wifi.env`. SSIDs and passwords are encrypted; the names aren't.
To change them, edit the file, commit and deploy:

```sh
SOPS_AGE_KEY_FILE=~/admin.txt sops secrets/wifi.env
```

Each network is two lines, with any name made of letters, digits and `_`:

```sh
home_ssid='My Network'
home_psk='the password'
```

## Replacing a host

Same name, new machine or disk: boot it as for a new host and run `nix run .#install -- <name> <ip>`. The script
restores the host's SSH key from Bitwarden, so its secrets decrypt with no re-encryption. Commit the new `facter.json`.
Data is not carried over; restore it from [Backups](#backups). Rehearse this once on a server before you depend on it.

If you restore `/home` and `/var` from the backups, follow the steps there and skip this one. If you start empty, the
new pool shares no snapshots with the old backups, so set those aside on Unraid or the host's backups fail. Destroy the
renamed dataset once you no longer need it:

```sh
zfs rename tank/fleet/<name> tank/fleet-<name>-old
```

To give a host a new identity instead, first delete its `age.pub` and its `fleet/<name>/ssh_host_key` item in Bitwarden.
Its SSH host key then changes, so afterwards clear the old one on every machine that connects to it, and on Unraid:

```sh
ssh-keygen -R <name>; ssh-keygen -R <ip>
ssh-keygen -R <name> -f /mnt/tank/appdata/fleet-backup/known_hosts   # on Unraid
```

To remove a host, delete its directory and run `SOPS_AGE_KEY_FILE=~/admin.txt nix run .#sops-sync`. This also gives each
file the host could read a new data key, so it can't decrypt later versions. It can still decrypt the old ones in git
history: if it was compromised, change every secret it could read. For a cloud server, also remove its node in the
Tailscale console.

## Backups

Every host snapshots `/var` and `/home` hourly. `/` is not backed up: it is rebuilt from this repo, and it holds the
SSH host key, which decrypts the host's secrets and is already in Bitwarden. Keep nothing there by hand.

At 15 past, Unraid pulls the new snapshots over SSH into `tank/fleet/<host>` and keeps 48 hourly, 30 daily and 12
monthly. It reads the host list from `hosts/` on GitHub's main branch and must be able to resolve each name (cloud
servers: through Tailscale's DNS). It sends one alert a day, after 9 AM, if a host's newest backup is over 7 days
old. Don't cover `tank/fleet` with a ZFS Director policy.

One-time setup, in the Unraid terminal (needs the Sanoid and User Scripts plugins):

```sh
zfs create -o mountpoint=/fleet -o canmount=off -o readonly=on -o exec=off -o setuid=off tank/fleet
mkdir -p -m 700 /mnt/tank/appdata/fleet-backup && cd /mnt/tank/appdata/fleet-backup
ssh-keygen -t ed25519 -N "" -C fleet-backup@unraid -f key
cat key.pub   # goes in nas/backup/key.pub; deploy every host after changing it
```

Then copy the files over with `scp nas/backup/{pull.sh,sanoid.conf} root@unraid:/mnt/tank/appdata/fleet-backup/`,
run `bash /mnt/tank/appdata/fleet-backup/pull.sh` once by hand, and add that line to User Scripts with the custom
schedule `15 * * * *`.

To restore a few files, download them from a snapshot in ZFS Director, or copy them from
`/fleet/<host>/home/.zfs/snapshot/` on Unraid. To restore a whole host, reinstall it as above, then:

```sh
host=dell3420
for d in home var; do
  snap=$(ssh root@unraid "zfs list -H -d 1 -t snapshot -o name -s creation tank/fleet/$host/$d | tail -1")
  ssh root@unraid zfs send -L -c "$snap" | ssh root@$host zfs receive -u -o mountpoint=legacy rpool/$d-new
done
ssh root@$host 'for d in home var; do zfs rename rpool/$d rpool/$d-old && zfs rename rpool/$d-new rpool/$d; done; reboot'
```

Once the host checks out, destroy `rpool/home-old` and `rpool/var-old` on it.

## Fleet status

`nix run .#status` shows, for each host, the commit it runs and whether it is `current` with `deploy`, `behind`,
`not on deploy` (a commit from another branch, or newer than `deploy`) or `dirty` (deployed from
a checkout with uncommitted changes; the commit shown is the one those changes sit on).

To check that a host pulls from the cache, merge any change to it, run `nix run .#build` on main, then deploy it: the
output should show paths copied from `https://attic.peltierco.com/fleet`, not built.
