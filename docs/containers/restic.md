# Restic

Restic (`backup/`) backs up Vaultwarden, Memos, Homarr and Nextcloud to a Synology NAS over SFTP. Backups are encrypted and deduplicated, so each run only sends what changed.

The apps come from [foxws/quadlets](https://github.com/foxws/quadlets), installed with [Pods](https://github.com/foxws/pods). The units use its volume and container names.

The timer runs on Monday, Wednesday and Friday at 10:30 (Amsterdam time). The NAS is on from 10:00 to 18:00, so this gives it time to boot and leaves room for retries and long runs. Each run has four steps:

1. `restic-apps` checks that the NAS is reachable. If it isn't, it fails without stopping anything and retries every 30 minutes, up to 6 times. Otherwise it stops Vaultwarden, Memos and Homarr, so their SQLite databases aren't copied mid-write, backs up their volumes and starts them again, even if the backup failed. This takes seconds.
2. When that succeeds, `restic-nextcloud` checks the NAS again, turns on Nextcloud's maintenance mode, dumps the database and backs up the dump and the `nextcloud-html` volume. It turns maintenance mode off again, even if the backup failed. This takes a minute or two.
3. When that succeeds, `restic-nextcloud-data` backs up the users' files while Nextcloud is running. A file changed during this run can be slightly out of step with the database. Nextcloud fixes that with `occ files:scan` after a restore.
4. When that succeeds, `restic-prune` removes old snapshots and frees their data. It keeps 7 daily, 8 weekly and 12 monthly snapshots of the apps and the Nextcloud config, and 7 daily, 4 weekly and 6 monthly of the Nextcloud files.

Steps 2 to 4 also retry every 30 minutes on failure, and wait up to an hour for a lock held by a manual `restic-nas` run.

Snapshots are tagged `apps`, `nextcloud` or `nextcloud-data`.

Syncthing is not a replacement for this: it syncs deletions and corruption to every device, and has no history.

## What gets backed up

| App | Source | Notes |
| --- | --- | --- |
| Vaultwarden | `vaultwarden-data` volume | Database, attachments, sends and `rsa_key*`. |
| Memos | `memos-data` volume | SQLite database and uploads. |
| Homarr | `homarr-appdata` volume | Also keep the `homarr-encryption-key` secret somewhere safe. Without it, a restore can't decrypt the integrations. |
| Nextcloud | `nextcloud-html` volume | `config/config.php` (with `secret`, `passwordsalt` and `instanceid`), `custom_apps/` and `themes/`. Without `config.php`, a restore can't log anyone in. |
| Nextcloud | `nextcloud.dump` in the `nextcloud-database` volume | `pg_dump` of users, shares, calendars, contacts and file metadata. |
| Nextcloud | `nextcloud-data` volume | Users' files, versions and trash bin. `appdata_*/preview` is skipped, as Nextcloud can regenerate it. |

Nextcloud's Postgres files aren't copied directly, as a copy of a running database may not be usable. The dump is written next to them in the same volume, and only the dump is backed up.

Not backed up: Redis (cache) and Nextcloud's live Postgres files (covered by the dump).

## Prepare the Synology

In DSM:

1. Control Panel → File Services → FTP → SFTP: enable SFTP (port 22).
2. Control Panel → User & Group → Advanced → User Home: enable the user home service. DSM needs this for SSH key login.
3. Control Panel → Shared Folder: create a shared folder `backup`. If the volume is Btrfs, tick "Enable data checksum".
4. Control Panel → User & Group: create a user `restic` with read/write access to `backup` only, and no access to other shares or apps.

SFTP paths start at the shared folder name, so the repository is `sftp:restic@nas.home.example.com:/backup/restic` (not `/volume1/backup`).

Optional but recommended: in Snapshot Replication, take daily snapshots of `backup` and keep them for 30 days. The server can delete files in the repository over SFTP, so if it is ever compromised, the backups could be wiped. NAS snapshots protect against that.

## Create the SSH key and secrets

On the server, create an SSH key for the backup only:

```bash
$ ssh-keygen -t ed25519 -N '' -C restic-backup -f ~/restic_key
```

Add `~/restic_key.pub` to the `restic` user on the NAS. DSM only allows SSH login for admins, so enable SSH temporarily (Control Panel → Terminal & SNMP → Enable SSH service) and log in with your admin account:

```bash
$ scp ~/restic_key.pub admin@nas.home.example.com:/tmp/
$ ssh admin@nas.home.example.com
$ sudo mkdir -p /var/services/homes/restic/.ssh
$ sudo mv /tmp/restic_key.pub /var/services/homes/restic/.ssh/authorized_keys
$ sudo chown -R restic:users /var/services/homes/restic
$ sudo chmod 755 /var/services/homes/restic
$ sudo chmod 700 /var/services/homes/restic/.ssh
$ sudo chmod 600 /var/services/homes/restic/.ssh/authorized_keys
```

The permissions matter: if they are looser, DSM ignores the key and asks for a password. Disable the SSH service again afterwards. SFTP keeps working.

Back on the server, test the key. You should get an `sftp>` prompt, and `ls` should show `backup`:

```bash
$ sftp -i ~/restic_key restic@nas.home.example.com
```

Store the key, the NAS host key and a new repository password as Podman secrets, then remove the key files:

```bash
$ podman secret create restic-ssh-key ~/restic_key
$ ssh-keyscan -t ed25519 nas.home.example.com | podman secret create restic-known-hosts -
$ openssl rand -base64 32 | tr -d "\n" | podman secret create restic-password -
$ rm ~/restic_key ~/restic_key.pub
```

Save the repository password outside the server, e.g. on paper or in a password manager that isn't this Vaultwarden. Without it, the backups can't be read. Show it with:

```bash
$ podman secret inspect --showsecret --format '{{.SecretData}}' restic-password
```

## Install

Replace `nas.home.example.com` in `restic-apps.container`, `restic-nextcloud.container` and `restic-prune.container` (two places each), `restic-nextcloud-data.container` and `restic-nas`. If you don't run all three apps, remove the missing ones from the `Volume=` and `systemctl` lines, otherwise the run fails. Without Nextcloud, set `OnSuccess=restic-prune.service` in `restic-apps.container` and remove the two Nextcloud units. Then copy the files. Quadlet doesn't handle timers, so the timer goes into the regular systemd directory. `restic-nas` is a helper for manual restic commands, with the same secrets and repository as the service:

```bash
$ mkdir -p ~/.config/containers/systemd ~/.config/systemd/user ~/.local/bin
$ cp -r templates/containers/backup ~/.config/containers/systemd/
$ mv ~/.config/containers/systemd/backup/restic-backup.timer ~/.config/systemd/user/
$ mv ~/.config/containers/systemd/backup/restic-nas ~/.local/bin/
$ systemctl --user daemon-reload
```

`RESTIC_MOUNT` optionally mounts a volume or directory at `/target`, for restores (see below). This also works in fish 3.1 and later.

Create the repository on the NAS (once):

```bash
$ restic-nas init
```

Run the first backup by hand while the NAS is on, and follow it. The Nextcloud and prune steps start by themselves after the apps step. With a lot of files in Nextcloud it can take hours, and if the NAS shuts down at 18:00, the next run picks up where it stopped. Later runs are much faster:

```bash
$ systemctl --user start restic-apps.service
$ journalctl --user -f -u restic-apps.service -u restic-nextcloud.service -u restic-nextcloud-data.service -u restic-prune.service
```

Then enable the timer:

```bash
$ systemctl --user enable --now restic-backup.timer
$ systemctl --user list-timers restic-backup.timer
```

## Check backups

List snapshots:

```bash
$ restic-nas snapshots
```

If a run was cut off (e.g. the NAS shut down mid-prune), restic may report a stale lock. Remove it with `restic-nas unlock`.

Verify the repository now and then, e.g. once a month. `--read-data-subset` also reads part of the actual data, which catches disk errors on the NAS:

```bash
$ restic-nas check --read-data-subset=5%
```

See the last run, or why it failed:

```bash
$ systemctl --user status restic-apps.service restic-nextcloud.service restic-nextcloud-data.service restic-prune.service
$ journalctl --user -u restic-apps.service -u restic-nextcloud.service -u restic-nextcloud-data.service -u restic-prune.service -n 100
```

## Restore

App snapshots contain `/source/vaultwarden`, `/source/memos` and `/source/homarr`. Nextcloud snapshots contain `/source/nextcloud-html` and `/source/nextcloud-database/nextcloud.dump`, and Nextcloud data snapshots `/source/nextcloud-data`. Pass `--tag` so `latest` picks the right one. Restore one app at a time into its volume. Stop the app first, then restore with `--delete`, so files that weren't in the snapshot are removed. This example restores Memos from the latest snapshot:

```bash
$ systemctl --user stop memos.service
$ RESTIC_MOUNT=memos-data:/target restic-nas restore latest:/source/memos --tag apps --target /target --delete
$ systemctl --user start memos.service
```

Use a snapshot ID from `restic-nas snapshots` instead of `latest` to go back further. Vaultwarden (`vaultwarden-data`) and Homarr (`homarr-appdata`) work the same way. Homarr needs the same `homarr-encryption-key` secret as before.

To get back a single file, restore into a directory instead and copy what you need:

```bash
$ mkdir ~/restore
$ RESTIC_MOUNT=$HOME/restore:/target restic-nas restore latest --tag apps --target /target --include /source/memos
```

### Nextcloud

Restore the config, files and database together, from snapshots of the same run. Stop the pod and restore both volumes with `--delete`:

```bash
$ systemctl --user stop nextcloud-pod.service
$ RESTIC_MOUNT=nextcloud-html:/target restic-nas restore latest:/source/nextcloud-html --tag nextcloud --target /target --delete
$ RESTIC_MOUNT=nextcloud-data:/target restic-nas restore latest:/source/nextcloud-data --tag nextcloud-data --target /target --delete
```

Restore the dump into the database volume without `--delete`, as that would remove the database files next to it. Then start only the database and load the dump:

```bash
$ RESTIC_MOUNT=nextcloud-database:/target restic-nas restore latest:/source/nextcloud-database --tag nextcloud --target /target
$ systemctl --user start nextcloud-database.service
$ podman exec -u postgres systemd-nextcloud-database pg_restore --clean --if-exists -U nextcloud -d nextcloud /var/lib/postgresql/nextcloud.dump
```

Start the pod. The restored `config.php` was saved in maintenance mode, so turn that off. Then rescan the files and tell the desktop clients that the server went back in time, so they don't delete newer files:

```bash
$ systemctl --user start nextcloud-pod.service
$ podman exec -u www-data systemd-nextcloud-app php occ maintenance:mode --off
$ podman exec -u www-data systemd-nextcloud-app php occ files:scan --all
$ podman exec -u www-data systemd-nextcloud-app php occ maintenance:data-fingerprint
```

### Old photo snapshots

Snapshots tagged `photos` are from the earlier Immich backup and are no longer pruned. When you no longer need them, list them and remove them by ID:

```bash
$ restic-nas snapshots --tag photos
$ restic-nas forget --prune <id> <id>
```

Test a restore once after setting this up, e.g. Memos into `~/restore`. A backup you have never restored from isn't proven to work.

## Offsite copy

The NAS is in the same place as the server, so a fire or theft takes out both. For an offsite copy, use Hyper Backup on the Synology to push the `backup` share to Synology C2 or B2. The data is already encrypted by restic.
