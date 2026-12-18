# dotfiles

NixOS fleet: one flake declares every host. See the fleet plan for the full design.

```
flake.nix          hosts are discovered from hosts/<name>/
admin-keys.nix     SSH keys for admin on every host (root only on the installer)
installer.nix      nix build .#installer -> ISO for physical machines
disko/             zfs.nix (cloud, servers), luks-ext4.nix (workstations)
modules/common.nix level 1: every host
modules/profiles/  level 2: cloud, server, workstation (one per host)
modules/services/  level 3: fleet.services.<name>.enable
hosts/<name>/      default.nix, age.pub, facter.json, secrets.yaml
keys/              admin.pub, recovery.pub (age public keys)
scripts/install.sh nix run .#install -- <name> <ip>
scripts/sops-sync.sh nix run .#sops-sync: regenerate .sops.yaml, re-encrypt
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

## Deploys (comin)

A merged PR is built by CI, pushed to the cache, and only then does the `deploy` branch move. Every host runs
comin, which polls `deploy` each minute. Servers switch on their own; workstations build in the background and
switch after you run `comin confirmation accept` (a desktop notification says when one is ready). Never push to
`deploy` by hand. To roll back, `git revert` on main.

To try a change on one host, push it to `testing-<name>`, rebased on main. comin activates it without adding a
boot entry, so a reboot returns to `deploy`.

One-time setup:

1. A host installed before comin was added needs one manual switch, after the first build on main:
   `ssh admin@<ip> sudo nixos-rebuild switch --flake github:peltierco-com/dotfiles/deploy#<name>`.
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

Then install it with `nix run .#install -- <name> <ip>` (see the plan). It saves the host's age key in
`hosts/<name>/age.pub`, regenerates `.sops.yaml` and re-encrypts the secrets, so open a PR with `hosts/<name>/`,
`.sops.yaml` and `secrets/` afterwards. Once it merges and builds, comin keeps the host current. To remove a host, delete its directory and run `nix run .#sops-sync`.

To check that a host pulls from the cache, merge any change to it, wait for CI, then run
`ssh admin@<ip> journalctl -u comin -f`: new paths should be copied from `http://192.168.64.50:8080/fleet`,
not built.
