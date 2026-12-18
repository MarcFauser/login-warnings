# login-warnings

Warnings that every interactive login shell on a Debian server shows, in every terminal
window: package updates and leftovers, programs and a kernel that only a restart brings up to
date, password logins over SSH, PostgreSQL databases with an outdated collation version, ZFS
volumes without their link, Node.js installed with nvm, systemd units that have failed,
firmware updates that fwupd knows of, and Docker images with a newer version in their registry.
Each
check writes one section of the display into `/run/login-warnings`, always with the time it ran
(`failed-units` asks systemd each time the display is shown instead), and where something is to
do, the command that does it: green when all is well, orange when something needs attention, red
when it is urgent, such as a security fix that is not installed or not yet running, or a unit
that has failed.

```
----- login-warnings v11.2.0 -------------------------------------------
Package updates: none
  lists from 2026-12-15 02:35:51 +01:00 (0 min ago)
  checked 2026-12-15 02:35:52 +01:00 (after apt update)
  check again: apt-updates-check

Failed units: none
  none of 292 loaded units has failed
  checked 2026-12-15 02:38:55 +01:00 (live, every time this is shown)
  check again: failed-units-check

Restart needed: none
  no program of 139 processes uses a replaced file
  checked 2026-12-15 02:35:55 +01:00 (after apt update)
  check again: restart-check

SSH password login: OFF
  sshd offers: publickey
  checked 2026-12-15 02:35:55 +01:00 (after apt update)
  check again: ssh-password-check

Checks: 4 green, 0 orange, 0 red
----- latest release checked 2026-12-15 02:35:55 +01:00 ----------------
```

Each server shows only the checks that fit it (see [Choosing the checks](#choosing-the-checks)):
this one has no PostgreSQL, no ZFS volumes, no Node.js from nvm, no fwupd and no Docker.

Every line stays below 80 columns, so nothing wraps in a normal terminal window. The line above
the closing one counts the checks by the color of their section, each number in its color when
it is above 0: in a small window, where the first sections have scrolled out of sight, it still
says whether something is red or orange.

Nine checks:

| Check | Reports |
| --- | --- |
| `apt-updates` | Package updates offered by the package lists, by name, security updates separately, how old the lists are, installed packages that no package source offers any more (in use, or left over from an older release), config files of removed packages that can go or must stay, and the `apt purge` command for exactly what can go; packages `apt autoremove` would remove, with an `apt remove` command for exactly those. |
| `pg-collation` | PostgreSQL databases whose collation version no longer matches glibc, with a fix script. Covers the Debian/PGDG clusters, the PostgreSQL bundled with the GitLab Linux package and PostgreSQL in Docker containers, and names any other PostgreSQL server on the host as not checked. |
| `ssh-password` | Whether the SSH server accepts password logins, where the setting comes from, and how to allow keys only. |
| `restart` | Programs that still use files an update has replaced, usually libraries: the services with a `systemctl try-restart` command for exactly those, systemd itself, logged-in users and Proxmox VE VMs; a newer kernel that only a reboot starts, and a boot loader set to an older kernel than the newest; whether the reboot flag (`/run/reboot-required`) is right, with a command that clears a wrong one; kernel packages installed in a container, which never boots them; red when one of the files or the kernel came with a security update. |
| `zvol-links` | ZFS volumes that have no link in `/dev/zvol`, so that a Proxmox VE VM using one does not start, with the commands that bring the link back; what the repair at boot re-triggered. |
| `nvm-node` | Node.js installed with nvm, which apt does not see: a newer release of the line, the security releases the installed or a running version lacks, a line past its end of life, versions left over, and which programs run on them, with the `nvm` commands and how the programs move to the new version (for pm2, the commands). |
| `failed-units` | systemd units in the state "failed", each with when and why it failed and what starts it (for a timer, its next run), with the commands that show why, start it again and clear the state. Asked each time the display is shown, not at boot, dpkg or apt update. |
| `firmware-updates` | Firmware updates that fwupd knows of, also those fwupd cannot install right now (with its reason): the installed and the newest version, the release date, the CVEs fixed in between, and the `fwupdmgr update` command; red when a release fixes a CVE. |
| `docker-updates` | Docker images whose registry has a newer image for this host's platform, whether a container uses them or not, images built here whose base image has a newer one, and containers that still run an older image than their tag: the versions or build dates, the containers, and the `docker compose` commands for exactly the services concerned (`docker pull` or `docker build --pull` for other containers, `docker image rm` as the other choice for an unused image). |

## How it works

| File | Purpose |
| --- | --- |
| `/usr/local/sbin/login-warnings` | Runs every enabled check, shows the results, switches checks on and off, installs updates. |
| `/etc/login-warnings.d/<check>` | One file per enabled check; its first line is the command that runs it. `<check>.off` is a check that is switched off. |
| `/etc/systemd/system/login-warnings.service` | Runs every enabled check once after every boot, after PostgreSQL has started (and after `gitlab-runsvdir.service`, which starts GitLab's PostgreSQL, and `docker.service`), after sshd listens (`ssh.service` or `ssh.socket`) and after the zvol link repair. |
| `/etc/systemd/system/login-warnings-zvol-repair.service` | Re-triggers udev at boot for ZFS volumes without a link in `/dev/zvol`, before Proxmox VE starts its guests. Enabled where ZFS is installed; runs only while `zvol-links` is switched on. |
| `/etc/dpkg/dpkg.cfg.d/login-warnings` | Runs every enabled check after every dpkg run (`post-invoke`). |
| `/etc/apt/apt.conf.d/80login-warnings` | Refreshes the package lists once a day and runs every enabled check after every apt update. |
| `/etc/profile.d/login-warnings.sh` | Runs `login-warnings show` in interactive login shells: in every terminal window, for every user, and never in scripts or file transfers. `show` puts the sections of all enabled checks into one frame and counts them by color at its end. |
| `/usr/local/sbin/apt-updates-check` | The `apt-updates` check; writes `/run/login-warnings/apt-updates`. |
| `/usr/local/sbin/ssh-password-check` | The `ssh-password` check; writes `/run/login-warnings/ssh-password`. |
| `/usr/local/sbin/pg-collation-check` | The `pg-collation` check; writes `/run/login-warnings/pg-collation`. |
| `/usr/local/sbin/pg-collation-fix` | Runs `REINDEX DATABASE` on every affected database, then `ALTER DATABASE ... REFRESH COLLATION VERSION`. The version is only refreshed if the reindex succeeded. With `--gitlab` it works on GitLab's bundled PostgreSQL. |
| `/usr/local/sbin/restart-check` | The `restart` check; writes `/run/login-warnings/restart`. With `--clear-reboot-flag` it removes a reboot flag that it finds wrong. |
| `/usr/local/sbin/zvol-links-check` | The `zvol-links` check; writes `/run/login-warnings/zvol-links`. With `--repair`, the repair the unit above runs at boot. |
| `/usr/local/sbin/nvm-node-check` | The `nvm-node` check; writes `/run/login-warnings/nvm-node`. |
| `/usr/local/sbin/failed-units-check` | The `failed-units` check; writes no file: `login-warnings show` runs it each time it shows the display. |
| `/usr/local/sbin/firmware-updates-check` | The `firmware-updates` check; writes `/run/login-warnings/firmware-updates`. |
| `/usr/local/sbin/docker-updates-check` | The `docker-updates` check; writes `/run/login-warnings/docker-updates`. |
| `/var/cache/login-warnings` | Node.js's release list and release schedule, downloaded by `nvm-node-check`; the registries' last answers about Docker images (`docker-updates`). Can be deleted at any time. |
| `/var/lib/login-warnings` | When the last apt update started and when it last reached a repository, and a marker while an apt update has not reached one; the latest release and when it was checked; the last zvol link repair that did something (`zvol-links-repair`); the Docker containers the last `pg-collation` check reached (`pg-collation-containers`), which the check at boot waits for. |

Nothing is ever silent: an empty login would look exactly like an all-clear. Every section
names date, time and trigger of its check (at boot, after a package change, after apt update,
by hand) and how to repeat it. A check that fails shows `CHECK FAILED` in orange and its last
successful result below. An enabled check without any result shows `NO RESULT` with the boot
time. `failed-units`, which runs while the display is shown, shows `CHECK FAILED` with the reason
when it does not finish within 10 seconds or prints nothing, and the display goes on.
`/run` is emptied at reboot, and the run at boot writes the results again.

The warnings come from the login shell and not from the login message (motd): sshd shows the
login message only once per SSH connection, and clients like Bitvise open further terminal
windows on the same connection.

## Choosing the checks

`install.sh` switches on `apt-updates` and `restart`, `failed-units` if systemd is the init
system (`/run/systemd/system` exists), `ssh-password` if an SSH server (`sshd`) is installed, `pg-collation` if PostgreSQL is installed locally (from the Debian or PGDG packages, or
bundled with the GitLab Linux package) or runs in a Docker container, `zvol-links` if ZFS has
volumes (`zfs list -t volume`), `nvm-node` if nvm has installed a Node.js
(`<home>/.nvm/versions/node`, or a running node of nvm), `firmware-updates` if fwupd is
installed (`fwupdmgr`), and `docker-updates` if Docker is installed (`docker`).
A check you switch off stays off when you install an update.

```bash
login-warnings list
login-warnings disable apt-updates
login-warnings enable apt-updates
```

`enable` runs the check at once and shows its result; `disable` removes its result, so the
login stops showing it immediately. If PostgreSQL is installed later, `login-warnings enable
pg-collation` switches its check on. Likewise `login-warnings enable zvol-links` for ZFS volumes
created later; if ZFS itself came later, run `bash /usr/local/src/login-warnings/install.sh`
again, which enables the repair at boot. For nvm installed later: `login-warnings enable nvm-node`,
for Docker installed later: `login-warnings enable docker-updates`.

Run every enabled check by hand and see the results, or a single check:

```bash
login-warnings
apt-updates-check
pg-collation-check
ssh-password-check
restart-check
zvol-links-check
nvm-node-check
failed-units-check
firmware-updates-check
docker-updates-check
```

## apt-updates: package updates

Debian does not refresh the package lists by itself. `apt-daily.timer` starts
`/usr/lib/apt/apt.systemd.daily` twice a day, but without an `APT::Periodic` setting the
script exits at once. `/etc/apt/apt.conf.d/80login-warnings` sets
`APT::Periodic::Update-Package-Lists "1"`, so the lists are refreshed once a day. Only the
lists are downloaded; no package is downloaded or installed.

The check itself downloads nothing. It simulates `apt-get dist-upgrade` on the lists on disk,
without locking and without writing apt's cache files, so it can run while apt or dpkg is
working. It runs after every apt update (by hand or from the timer), after every dpkg run (so
installed updates leave the list) and at boot.

It also asks `apt-cache policy` which versions the package lists offer of every installed
package, and names the packages whose installed version none of them offers any more. Such a
package gets no updates, security updates included, and the simulation does not show it: its
package source was removed or the source file emptied, it was installed from a `.deb` file, or
it is left over from an older Debian release (libraries such as `libssl1.1` stay installed
after a release upgrade, and most of them are marked as installed by hand, so `apt autoremove`
keeps them).
`apt list '~o'` does not find all of them, because it matches only a package whose name no
source knows: when the source of a newer version is gone and Debian still offers an older
version under the same name, which apt never installs over the newer one, `~o` lists nothing.

### In use or left over

A package without a source is either software that runs and gets no updates, the urgent case,
or a leftover that nothing needs. The check tells them apart and lists them separately:

- **In use** (red): a running process has one of its files mapped (a library or the
  executable), it ships a systemd unit that is enabled or active, it is the running kernel or
  one that apt keeps, or an installed package depends on it, directly or through another
  package in use. A package that depends on one in use belongs to the same software and is in
  use too, like `mariadb-server-compat` next to `mariadb-server`. A dependency counts only when
  no installed package with a source satisfies it, by name or as something it provides: in
  `media-types | mime-support` an installed `media-types` is enough, and a dependency on
  `libgcc1` is met by `libgcc-s1`, which provides it. A package's files are compared with the
  mapped ones after resolving their directories (`/lib` is `/usr/lib`), not the files
  themselves: a link a package ships to another package's library (`libatomic.so` in
  `libgcc-10-dev`) does not make it in use.
- **Left over** (orange): nothing of the above. apt's simulated purge of all leftovers must
  remove nothing else; if it would, they all count as in use. "Now" is the limit: a program
  that only runs now and then, from cron or by hand, is not seen.

A package that cannot be checked counts as in use.

### Config files of removed packages

A package removed without purging leaves its config files and the dpkg state `rc` (or `ic`).
Debian's release notes advise `apt purge '?config-files'` after a release upgrade, but purging
runs the package's `postrm` script, and on real servers that broke what an installed package
needs. A package with config files left must stay when its purge would

- switch off a systemd unit with `deb-systemd-helper` that an installed package now ships
  (`pve-kernel-helper` and `proxmox-boot-cleanup.service` of `proxmox-kernel-helper`;
  `ifupdown` and `networking.service` of `ifupdown2`),
- delete a file that an installed package owns or has registered with `ucf` (`grub-pc` and
  `/etc/default/grub` on a host that boots with `grub-efi-amd64`); a path that the script
  builds with a variable or a wildcard (`rm /etc/nginx/modules-enabled/$to`) stands for what
  lies below its beginning, not for the directory it stops in,
- delete a link that nobody owns but that points to a file of an installed package
  (`pgdg-keyring` and `/etc/apt/trusted.gpg.d/apt.postgresql.org.gpg`, through which apt
  trusts the PostgreSQL repository with the key of `postgresql-client-common`), or
- delete a conffile from its own file list that another installed package owns.

The others can go. The first three were seen on real servers; the last is a precaution and has
not been seen: when a conffile moves to another package, dpkg normally takes it off the old
package's list (as with `/etc/magic` from `libmagic1` to `libmagic1t64`). None of this is a
proof: the check reads the `postrm`, it does not run it, and it reads the shell commands `rm`,
`ucf` and `deb-systemd-helper`: a `postrm` in another language, like the Perl script of a Proxmox
VE kernel, shows it nothing. Nor can it see a `postrm` that deletes data no package owns, such
as a database or a data directory: for a package of software that keeps data, read the script
before purging it.

Paths are read the way dpkg knows them. On a merged `/usr` (`/lib` is a link to `usr/lib`,
likewise `/bin`, `/sbin`, `/lib32`, `/lib64`, `/libx32`), dpkg finds a file only under the
name its package recorded: a Debian 13 kernel's modules are `/usr/lib/modules/...`, while its
`postrm` deletes `/lib/modules/$version/...`. So a path below these links is looked up in both
spellings, and only where they are links. A variable that the `postrm` sets once, unindented
and to a fixed value, is put in first: the kernel's `version=6.12.117+deb13-amd64` makes the
path its own module directory instead of everything below `/lib/modules/`, where the modules of
every installed kernel are. A variable set again, or by a `for` loop or `read`, stays a
pattern.

Should a conffile ever be in the way, the package can still be purged and the file brought
back by its owner: `apt install --reinstall -o Dpkg::Options::=--force-confmiss <owner>`
installs config files that are missing. Local changes to the file are lost that way, so keep a
copy first.

### The command

When something can go, the section ends with an `apt purge` command that names exactly the
leftovers and the config files that can go, never a pattern like `'?obsolete'`, which would
take packages in use and config files that must stay along. It has no `-y`: apt lists what it
would remove and asks first. Long commands are split with backslashes so that they can be
copied in one piece.

### Packages apt no longer needs

The check also simulates `apt autoremove` and names what it would remove: packages installed
automatically that nothing installed needs any more and that `APT::NeverAutoRemove` does not
keep. Most of them still have a source and show up nowhere else, an old kernel above all. Those
without a source are listed once, as in use or left over. The section ends with an `apt remove`
command for exactly these packages, not `apt purge`: a removal leaves their config files, and
the next check names those as config files of removed packages and says whether they can go or
must stay, as for any other removed package.

### Kernels

Old kernels show up as left over once their version has left the archive, and the command
names them. The kernel that apt keeps as a fallback is not reported: apt keeps the running
kernel and the newest ones, two in all unless `APT::NeverAutoRemove::KernelCount` says more, and
the check applies the same rule. The newest kernel is reported as in use when no source offers
it, because then the kernel gets no updates. Proxmox VE kernels (`proxmox-kernel-*`) are not kernels to apt:
Proxmox keeps them through `APT::NeverAutoRemove`, which the check does not read, so one would
be reported if the Proxmox repository stopped offering it. On a Proxmox VE 9 host checked on
2026-11-16 the repository offered every installed kernel and all older versions. An old kernel
that apt would autoremove and that still has a source appears under packages apt no longer
needs. A kernel installed by hand is never one of them: apt keeps it until it is removed by name.

| State | Section |
| --- | --- |
| no updates | `Package updates: none` (green) |
| updates | `Package updates: 3 (0 security)`, the package names (orange) |
| security updates among them | `Package updates: 3 (2 security)`, a `security:` and an `other:` line (red) |
| last apt update reached no repository or did not finish | an extra line saying so (orange) |
| lists older than two days | an extra line: the daily apt update has not run (orange) |
| no apt update since installation | an extra line asking for `apt update` (orange) |
| installed packages in use that no package source offers | an extra line naming them and `show: apt-cache policy <package>` (red, as they get no security updates) |
| packages left over without a source | `left over, without a source and not in use now:` and their names (orange) |
| packages apt no longer needs | `no longer needed, apt autoremove would remove them:`, their names, and the `apt remove` command for exactly those (orange) |
| config files of removed packages that can go | `config files of removed packages that can go:` and their names (orange) |
| config files that must stay | `config files of removed packages that must stay:`, each with the reason (no change of colour) |
| something can go | `remove what can go`, then the `apt purge` command for exactly those packages |
| check failed | `Package updates: CHECK FAILED` with apt's error, then the last successful result (orange); exit status 1 |

Below the title every section shows how old the lists are, when the check ran and how to run
it again. The whole section takes the colour of its most serious line: red before orange
before green.

Two days is the limit for old lists because `apt.systemd.daily` refreshes once per calendar
day and `apt-daily.timer` (6:00 and 18:00, up to 12 hours random delay) runs at least once
between 6:00 and 18:00 every day: with a working refresh at most about 42 hours pass between
two updates.

The apt hooks record when an apt update starts and when it reaches a repository. apt runs its
success hook as soon as at least one repository was fetched, also when another one fails
(measured with apt 3.0.4). So the check reports an apt update that reached no repository at
all, but not a single failing repository among working ones; `apt update` itself shows that.

The start hook also leaves a marker that the success hook removes, and the check reports an
apt update as unfinished while the marker is there. It does not compare the two times: when the
clock is set back during an apt update, for example by NTP at boot, the success time can lie
before the start time.

## pg-collation: PostgreSQL collation versions

PostgreSQL databases using the libc collation provider record the glibc collation
version they were created with. After a glibc upgrade, typically a Debian release
upgrade, the sort order of text may have changed. B-tree indexes on text columns are
stored in the old order, so lookups can miss rows and unique indexes can let
duplicates through until the indexes are rebuilt.

PostgreSQL only reports this as a warning on every new connection:

```
WARNING:  database "example" has a collation version mismatch
DETAIL:  The database was created using collation version 2.36, but the operating system provides version 2.41.
```

Applications usually ignore this warning, so it goes unnoticed until someone opens a
psql session. The check makes it visible at login instead.

A database counts as affected when its stored collation version differs from the version
the running server reports, or, for the libc provider, from the glibc installed on disk.
The second catches a glibc update before PostgreSQL is restarted; the warning then asks for
a reboot or a PostgreSQL restart first.

| State | Section |
| --- | --- |
| everything fine | `PostgreSQL collation: OK` and the clusters that were checked, e.g. `clusters: port 5432, GitLab, container joplin-db` (green) |
| mismatch | `PostgreSQL collation: VERSION MISMATCH` with the affected databases and the fix (orange) |
| glibc on disk newer than the running server | the same, with `(glibc on disk: 2.41)` behind the database and the advice to reboot or restart PostgreSQL first (orange) |
| a PostgreSQL server the check cannot reach | `PostgreSQL also runs here, not checked:` with its process id and cgroup, below any of the other states (orange) |
| no running cluster | `PostgreSQL collation: NOTHING CHECKED` (orange), so that an empty check never reads as OK |
| check failed | `PostgreSQL collation: CHECK FAILED`, the cluster (port, GitLab or container), then the last successful result (orange); exit status 1 |

Requirements: PostgreSQL 15 or newer from the Debian or PGDG packages, bundled with the GitLab
Linux package, or in a Docker container; older versions do not track the collation version per
database and are skipped. Standby clusters are skipped; the reindex on the primary is replicated
to them.

GitLab's bundled PostgreSQL runs as the user `gitlab-psql` under `/var/opt/gitlab`, outside
`pg_lsclusters`; the check reaches it through `gitlab-psql`. It links against the system
glibc, so a Debian release upgrade affects it like any other cluster. The check includes it
when runit supervises it (`/opt/gitlab/service/postgresql`) and it is running; at boot it waits
up to 60 seconds for it to answer, because runit starts it only after
`gitlab-runsvdir.service`.

### PostgreSQL in Docker containers

The check finds PostgreSQL by its server process, a process named `postgres` whose parent is not
one, and looks at its cgroup: `docker-<id>.scope` (Docker's systemd cgroup driver) or
`/docker/<id>` (the cgroupfs driver) names the container. So the image does not matter. It
queries the container with `docker exec` and `psql` inside it, as the user the official
`postgres` image makes superuser: `POSTGRES_USER` (or the file `POSTGRES_USER_FILE` names), else
`PGUSER`, else `postgres`. That image lets local users in without a password (`local all all
trust` in `pg_hba.conf`). The role `postgres` does not exist when `POSTGRES_USER` names another
one, which is why the check does not simply use it. An image without `psql`, or one that asks
local users for a password, makes the check fail for that container (`CHECK FAILED`), never pass
in silence.

A container brings its own glibc, the one of its image, so only the version the running server
reports counts there; the host's glibc on disk does not. A mismatch shows up when a container is
recreated from an image with a newer glibc on a data folder made with an older one, for example
from `postgres:16` on Debian 12 (glibc 2.36) to `postgres:16` on Debian 13 (2.41).

At boot `login-warnings.service` runs after `docker.service`. Docker has started the containers
with a restart policy by then (measured: their networks came up before Docker reported ready),
but PostgreSQL inside may still be starting. So the check waits up to 60 seconds for every
container of the last run that runs to answer
(`/var/lib/login-warnings/pg-collation-containers`), and checks it even if its server process was
not seen yet: one that never answers fails the check instead of dropping out of it.

Any other PostgreSQL server process (podman, a cluster in a unit of its own) is named in the
section as not checked, with its process id and cgroup, and the section turns orange. The servers
of a guest of this host, an LXC container, are left out: the guest runs its own check. Docker in
such a guest is the guest's too.

### Fixing a mismatch

When the warning appears, rebuild the indexes and reboot:

```bash
runuser -u postgres -- /usr/local/sbin/pg-collation-fix
reboot
```

While indexes are rebuilt, queries on the affected tables have to wait. On large
databases, stop the applications using them first.

If a database fails, the script continues with the others, keeps the old collation
version for the failed one and exits with status 1. The warning stays until that
database is fixed as well. The most likely cause is a duplicate key error: the changed
sort order has let duplicates into a unique index. Resolve the duplicates and run the
script again.

Right after a glibc upgrade, the running PostgreSQL server still uses the old glibc until
it is restarted. A reindex then would still sort the old way, so the warning asks for a
reboot first, or for a PostgreSQL restart (`systemctl restart postgresql`, which restarts all
clusters, or `gitlab-ctl restart postgresql` for GitLab) followed by `pg-collation-check`.
After a reboot the check runs by itself.

#### GitLab

For GitLab's bundled PostgreSQL the warning gives GitLab's own procedure ("Rebuild all
indexes" in GitLab's documentation on upgrading the operating system for PostgreSQL): stop
GitLab except its PostgreSQL, rebuild, start it again.

```bash
gitlab-ctl stop && gitlab-ctl start postgresql
/usr/local/sbin/pg-collation-fix --gitlab
gitlab-ctl start && pg-collation-check
```

`pg-collation-fix --gitlab` runs as root and works through `gitlab-psql`. It turns off the
statement timeout of one minute that GitLab sets, and it refuses to rebuild while other GitLab
services are still running.

#### Docker containers

For a container, stop the containers that use its databases, rebuild, start them again:

```bash
/usr/local/sbin/pg-collation-fix --docker <container>
pg-collation-check
```

`pg-collation-fix --docker` runs as root, through `docker exec`, as the same user the check uses.
It refuses a container that is not running and one that runs a standby. It cannot know which
containers use the database, so stopping them is up to you. A reboot is not needed: the server
in the container already runs with the glibc of its image.

## ssh-password: SSH password login

A server that accepts passwords over SSH can be attacked by guessing them, and on a public
address such attempts never stop. Debian's sshd accepts passwords unless told otherwise:
`/etc/ssh/sshd_config` leaves `PasswordAuthentication` commented out, so sshd's default `yes`
applies.

sshd reads its configuration when it starts, so the check asks two sources:

- **The running sshd.** The check connects to it on the local address it listens on
  (`127.0.0.1` or `::1` for a wildcard listener) and asks which authentication methods it
  offers, with the `none` request every SSH client sends first. Nothing logs in, no key or
  agent is used, and nothing is written to root's SSH files. sshd logs `Connection closed by
  authenticating user root 127.0.0.1 port ... [preauth]`.
- **The configuration on disk.** `sshd -T -C` gives the settings for the same connection (root
  from that address), and sshd's debug output (`sshd -T -ddd`) names the file and line each
  setting comes from.

Password login counts as on when sshd offers `password` or `keyboard-interactive`; with PAM,
keyboard-interactive asks for the account's password as well.

| State | Section |
| --- | --- |
| no password login | `SSH password login: OFF` and the methods sshd offers (green) |
| password login | `SSH password login: ON`, the methods, whether root may use a password (`PermitRootLogin`), where `PasswordAuthentication yes` or `KbdInteractiveAuthentication yes` comes from (a file and line, sshd's default, or a Match block), and how to allow keys only (orange) |
| password login, but the configuration on disk allows keys only | `ON` and the command that restarts sshd (orange) |
| keys only, but the configuration on disk allows passwords | `ON AFTER RESTART`: sshd uses it when it restarts, at the latest at the next boot (orange) |
| an account with an empty password got in | `ON` with that line (orange) |
| `sshd -T` fails or sshd does not answer | `SSH password login: CHECK FAILED` with the reason, then the last successful result (orange); exit status 1 |
| no SSH server installed | `SSH password login: NOTHING CHECKED` (orange) |

`Match` blocks change settings per user, group, address or host, and the check evaluates them
only for root from the local address. A block like `Match Address 10.0.0.0/8` with
`PasswordAuthentication yes` allows passwords from that network while the check sees keys only,
so every section lists the Match blocks sshd reads, also those in included files.

### Allowing keys only

First make sure that a key login works, in a second window that stays open. Then, on a
Debian server whose `/etc/ssh/sshd_config.d` holds no `10-key-only.conf` yet (the section
shows these lines itself when they would work):

```bash
printf '%s\n' 'PasswordAuthentication no' 'KbdInteractiveAuthentication no' > /etc/ssh/sshd_config.d/10-key-only.conf
```

```bash
sshd -t && systemctl restart ssh && ssh-password-check
```

Debian's `sshd_config` includes `/etc/ssh/sshd_config.d/*.conf` near its top (line 12 in
Debian 13), and sshd keeps the first value it reads. So this file wins over a
`PasswordAuthentication yes` further down in `sshd_config` and over a file that sorts after it,
such as `50-cloud-init.conf`. A value set before the `Include` line, or in a file that sorts
before it, still wins. The check works this out from sshd's debug output, which names every
file an `Include` reads, in the order sshd reads them, and the file and line of every setting.
It shows the command only when the file would decide; otherwise it says what to change: the
file itself when it exists already, the line sshd reads first, `/etc/ssh/sshd_config` when no
`Include` reads the file, or the Match block that sets the value.

Use `restart`, not `reload`: where sshd is socket-activated (`systemctl is-active ssh.socket`
says `active`), `systemctl reload ssh` ends sshd with "Cannot bind any address", and only the
next connection starts it again, through the socket (measured 2026-11-14, Debian 13, OpenSSH
10.0).

A server that should accept passwords: `login-warnings disable ssh-password`.

The check runs at boot, after dpkg and apt update and by hand; after a change to sshd's
configuration, run `ssh-password-check` (the command above ends with it). OpenSSH 9.8 and newer
refuse addresses for a while that keep failing to log in (`PerSourcePenalties`, from 15 seconds
of penalty on by default); five checks within 0.3 seconds were not refused (OpenSSH 10.0,
measured 2026-11-14).

## restart: programs that use replaced files

An update replaces a library on disk, but a program that is already running keeps using the old
one, with its bugs and security holes, until it is restarted. dpkg replaces a file by renaming
the new one over it, so the running program still maps the old file, and the kernel names it
`<path> (deleted)` in `/proc/<pid>/maps`. The maintainer scripts of many packages restart their
own services; what is left shows up here. Debian has two tools for this question, `needrestart`
and `checkrestart` (in `debian-goodies`); the check follows their method and needs neither.

It reads the executable mappings of every process, as `needrestart` does: a deleted log or
data file is not code and needs no restart. It leaves out what is deleted by design: SysV shared
memory, `memfd` (where dotnet keeps executable code), `/dev`, `/tmp`, `/run` and a few JIT
files. Each process is assigned by its cgroup:

| cgroup of the process | shown as |
| --- | --- |
| `/system.slice/.../<unit>.service`, or a cgroup below it | the service, with `systemctl try-restart` for exactly these |
| a service that should not be restarted on the fly | `restart with care, or reboot` |
| `/init.scope` (PID 1) | `systemd itself: systemctl daemon-reexec` |
| `/user.slice/user-<uid>.slice/...` | the user, who logs out and in again |
| `/qemu.slice/<vmid>.scope` (Proxmox VE: its `kvm` and `swtpm`) | the VM, which needs to be stopped and started |
| anything else | the program and its PID |

The services that should not be restarted on the fly are those that `needrestart` does not
restart by itself (`override_rc`: dbus, systemd-logind, networking, NetworkManager, getty,
docker, lxc, lxcfs, libvirt, display managers, oneshot jobs and others) and `checkrestart`'s
`dangerous-unit` list (dbus, systemd-logind, gdm, console-getty).

A process whose root directory is another file system than PID 1's and that is not part of a
system service runs in a container; the files in its maps are the container's. It is only
counted, and the login-warnings inside the container sees it. Neither the mount namespace nor
the root alone tells a container (measured on a Debian 13 container, 2026-11-25): services with
`ProtectSystem` or `PrivateTmp` have a mount namespace of their own but the same root, Docker
containers have a root of their own, and postfix's chrooted `pickup` has another root but runs
in `postfix.service`.

When systemd itself or one of the careful services is among them, the section says first that a
reboot covers all of this: that is usually the case after an update of a library systemd links,
such as libzstd, which then shows up in almost every process.

The section turns red when one of the replaced files came with a security update, and names the
packages: the package that owns the file's path now (`dpkg -S`, in both spellings on a merged
`/usr`, and as `<name>.so.*` for a library whose new version has another file name) has its
installed version from a security archive (`-security/` in `apt-cache policy`). The running
programs do not have that fix yet. A security update that is not installed at all is not counted
here; `apt-updates` names it.

`restart-check --details` lists every process with the replaced files it uses.

### The kernel

A newer kernel runs only after a reboot, and a reboot starts the kernel the boot loader is set
to, which need not be the newest. The check compares three: the running kernel (`uname -r`), the
newest of the kernel images in `/boot` (1 MB or more, as `needrestart` counts them), and the one
the boot loader starts next:

- With GRUB: `next_entry` from `grubenv` if it is set (`grub-reboot`, one boot only), else the
  default that `grub.cfg` sets from `GRUB_DEFAULT`, which for `saved` is `saved_entry`
  (`grub-set-default`). The entry is looked up in `grub.cfg` the way GRUB does, by index, id or
  title, with `>` into a submenu, and its `linux` line names the kernel. A pin of
  `proxmox-boot-tool` reaches GRUB as `GRUB_DEFAULT` and is named as such.
- Where `proxmox-boot-tool` keeps the kernels on ESPs (`/etc/kernel/proxmox-boot-uuids`), its pin
  for the next boot, else its pin. Without a pin, `proxmox-boot-tool` (`proxmox-kernel-helper`
  9.2.3) puts the two newest kernels on its ESPs among others and leaves the boot loader there at
  its default: systemd-boot's `loader.conf` says `default proxmox-*`, which starts the newest
  entry, and GRUB's `grub.cfg` on the ESPs is written by `update-grub` with `GRUB_DEFAULT`, whose
  entry 0 is the newest kernel. The ESPs are not mounted, so the check reads what the boot loader
  reported at boot: `LoaderInfo` names systemd-boot (or GRUB; behind shim it is not set), and
  systemd-boot keeps an entry set with `bootctl set-oneshot` or `set-default` in
  `LoaderEntryOneShot` and `LoaderEntryDefault`, which then counts. For GRUB it reads
  `GRUB_DEFAULT` from `/etc/default/grub` and `/etc/default/grub.d/*.cfg`: with `0` (or none) the
  newest kernel boots next, with anything else (`saved`, an entry) it is not known, as the saved
  entry lies on the ESPs. `/boot/grub/grub.cfg` does not count there, GRUB does not read it.
  Measured on two Proxmox VE 9 hosts (2026-12-17): systemd-boot had chosen the newest entry at the
  last boot (`LoaderEntrySelected`), and the `grub.cfg` on the other host's ESP had default `0`
  with the newest kernel first.

When a reboot starts another kernel than the running one, the section names it (`Restart needed:
kernel`), with the rest of what needs a restart, which a reboot covers too. A boot loader set to
an older kernel than the newest gets a line of its own and turns the section orange, also when it
is set to the running one and a reboot would change nothing. On x86 the check also reads the
version string in the image of the running release (the bzImage header, as `needrestart` does):
a Debian kernel update keeps the release, so a build that differs from the running one (`uname
-v`) needs a reboot as well. The kernel's package from a security archive turns the section red,
like a library.

A container runs its host's kernel, and `uname -r` names that one, so in a container the kernel is
not compared; its host checks its own. A container is told by `systemd-detect-virt --container`,
else by `container=` in PID 1's environment (LXC and systemd-nspawn set it). A kernel package in a
container is never booted and only takes space and updates, so it is reported as one to remove,
in orange, with an `apt purge` command. The command comes from apt's own simulation of purging the
packages that own the kernel images, so it names everything apt would remove, and what goes along
without being a kernel package is named in a line of its own. If apt would install another
kernel instead, the section says so and gives no command. A reboot flag naming a kernel package
is wrong in a container.

How a kernel gets into a container, seen on an LXC guest of Proxmox VE: Debian's metapackage
`wireguard` requires `wireguard-modules | wireguard-dkms`, and `linux-image-rt-amd64` provides
`wireguard-modules`, so `apt install wireguard` brings a kernel along, which `apt upgrade` then
updates every month. In a container WireGuard uses the host's module, and `wireguard-tools` is
all it needs. Purging the kernel removes `wireguard` too. Check that `wireguard-tools` is marked as
installed by hand (`apt-mark showmanual wireguard-tools`): an automatically installed package that
nothing needs any more is what `apt autoremove` removes.
And `wireguard-tools` recommends the module: naming it on the purge command line
(`wireguard-tools+`) made apt install another kernel. Before 8.0.1 such a container showed
`Restart needed: kernel` for good, as no reboot of the container could start that kernel.

Not seen: scripts of interpreters (Python, Perl) whose modules changed, a file that is changed in
place instead of replaced, what systemd-boot starts where `proxmox-boot-tool` does not manage it,
and an ESP that `proxmox-boot-tool` has not brought up to date (`proxmox-boot-tool status` shows
the kernels on each). The result is the state when the check last ran: after restarting
something by hand, run `restart-check`.

| State | Section |
| --- | --- |
| nothing uses a replaced file | `Restart needed: none` and how many processes were read (green) |
| something does | `Restart needed: 2 services, systemd, 1 user`, the lists and commands above (orange) |
| a replaced file came with a security update | the same, with `security updates that the running programs do not have yet:` and the packages (red) |
| only processes in containers do | `none`, with a line that counts them (green) |
| a reboot starts another kernel | `Restart needed: kernel`, e.g. `kernel: 7.0.14-30-pve runs, a reboot starts 7.3.6-1-pve` (orange; red when the kernel came with a security update) |
| the boot loader is set to an older kernel than the newest | `the boot loader starts …, not the newest installed …` with where that comes from (orange, also under `none`) |
| a container with kernel packages installed | `kernel: this container (lxc) runs the host's kernel …; a kernel installed here is never booted …`, then `apt purge …` and what else it removes (orange, under `none`) |
| a reboot flag that is wrong | `reboot flag (/run/reboot-required) set for: …`, `wrong: …` and `clear it: restart-check --clear-reboot-flag` (orange, also under `none`) |
| a reboot flag that is right | the same with `right: …`, next to what needs the reboot |
| a reboot flag that cannot be judged | the same with `not judged: …` and no command (orange) |
| no process could be read | `Restart needed: CHECK FAILED`, then the last successful result (orange); exit status 1 |

### The reboot flag

Maintainer scripts write `/run/reboot-required`, with the packages that asked for it in
`/run/reboot-required.pkgs`. Update tools and monitoring read it: unattended-upgrades reboots on
it when it is told to, and PatchMon reports "Reboot flag file exists". Only a reboot clears it,
as `/run` is a tmpfs. Two writers set it more often than a reboot is needed (both read on a
Proxmox VE 9 host, 2026-11-30):

- Proxmox VE's kernel hook `/etc/kernel/postinst.d/zzz-proxmox-reboot-required`
  (`proxmox-kernel-helper`) sets it for every kernel installed whose release is not the running
  one. It does not ask whether that kernel is newer or whether the boot loader starts it. On a
  host that runs an opt-in kernel series, every update of the default series sets it, and the
  default series cannot be removed: `proxmox-ve` depends on it through `proxmox-default-kernel`.
- `dbus.postinst` sets it on every upgrade of `dbus` while any `dbus-daemon` runs, whether or not
  the daemon's files changed.

The section shows the flag with the packages it names and judges each one with what the check
measured:

| The flag names | right when | wrong when |
| --- | --- | --- |
| a kernel package (one that ships `/boot/vmlinuz-<release>`) | a reboot starts another kernel or a new build | the boot loader starts the running kernel again, or this is a container, which never boots a kernel of its own |
| `dbus` | a running `dbus-daemon` of this system uses a replaced file | none does |

A kernel that only a reboot starts makes the flag right, whatever it names. Not judged: any other
package (firmware, microcode and the like), a kernel package when it is not known which kernel
boots next (on a `proxmox-boot-tool` host with a GRUB default other than 0, see above), the running
release on a system whose kernel build is not read (not x86), and a flag without a package list.
A flag turns the section orange.

```text
Restart needed: none
  reboot flag (/run/reboot-required) set for:
  proxmox-kernel-7.0.14-31-pve-signed
  wrong: a reboot starts 7.3.6-1-pve (GRUB default), the kernel that runs
  now
  clear it: restart-check --clear-reboot-flag
  no program of 1032 processes uses a replaced file
```

When the flag is wrong for every package it names, the section offers
`restart-check --clear-reboot-flag`. The command runs the check again and removes both files only
if the flag is still wrong, no dpkg runs (a kernel's hooks may be halfway, the boot loader not yet
updated) and neither file changed during the check. Otherwise it says why and exits with status 1.
Monitoring that reads the flag sees the change with its next report.

## zvol-links: links of ZFS volumes

ZFS turns every volume (zvol) into a block device `/dev/zd<N>`, and udev gives it a link
`/dev/zvol/<pool>/<volume>` (`60-zvol.rules`, which names it with `zvol_id`). Proxmox VE opens a
VM disk on ZFS through that link. When udev fails on a zd device at boot, it logs
`zd640: Failed to process device, ignoring: Unknown error 512` and does not try again;
`zfs-volume-wait.service` only waits, and Proxmox VE starts its guests without waiting for it.
Proxmox VE then waits 300 seconds for the link and refuses to start the VM
(`no zvol device link for 'vm-114-disk-2' found after 300 sec`). Triggering udev again for that
device brings the link back, without a reboot. On one Proxmox VE 9 host the journal showed the
udev message in 3 of 99 boots, under kernels 6.14 and 7.0.

Which volumes should have a link follows `zvol_wait` (OpenZFS 2.4.4): not those with
`volmode=none`, nor `volmode=default` while the module's `zvol_volmode` is 3, nor redacted
volumes, volumes whose key is not loaded, or a partially received volume without a
`<name>/%recv` clone. A link counts when it leads to a block device, as Proxmox VE checks it.

### The repair at boot

`login-warnings-zvol-repair.service` runs `zvol-links-check --repair --trigger boot` after the
pools are imported (`zfs-import.target`) and before `pve-guests.service`. It waits until udev is
idle (`udevadm settle`), re-triggers udev (`udevadm trigger --action=add /dev/zd<N>`) for every
volume that has no link while its zd device exists, at most three times each, and checks again,
for at most 60 seconds. A volume without a zd device is waited for, not triggered: ZFS has not
created the device yet, so udev has nothing to process. What the repair did goes to the journal
(`journalctl -u login-warnings-zvol-repair`), to a record of this boot in `/run/login-warnings`,
and, when it re-triggered something or a link is still missing, to
`/var/lib/login-warnings/zvol-links-repair`, which later boots show as the last repair. A link
the repair cannot bring back is reported as missing, and the VM fails as before. The service
runs only while the check is switched on.

`zvol-links-check --repair --dry-run` says what the repair would do and changes nothing.
`zvol-links-check --repair` by hand repairs the same way but records nothing, so that the
section never calls it a repair at boot; run `zvol-links-check` afterwards.

| State | Section |
| --- | --- |
| every volume has its link | `Zvol links: OK`, how many volumes, and whether the repair ran in this boot (green) |
| the repair at boot re-triggered udev | `Zvol links: REPAIRED AT BOOT`, the volumes and their zd devices, when, and udev's message (orange) |
| a volume has no link | `Zvol links: MISSING`, the volumes with zd device and VM, then `udevadm trigger --action=add /dev/zd<N> && udevadm settle` and `qm start <vmid>` for exactly those (red) |
| udev failed on a partition of a zd device in this boot | an extra line naming it; Proxmox VE needs no partition links (orange) |
| an earlier boot needed a repair | `last repair in an earlier boot:`, the time and the volumes (no change of colour) |
| ZFS not loaded, or no volume that should have a link | `Zvol links: NOTHING CHECKED` (orange) |
| `zfs list` fails | `Zvol links: CHECK FAILED` with zfs's message, then the last successful result (orange); exit status 1 |

The section shows the state when the check last ran: at boot after the repair, after dpkg and apt
update, and by hand. After bringing a link back by hand, run `zvol-links-check`.

## nvm-node: Node.js installed with nvm

nvm installs Node.js into `<nvm dir>/versions/node/v<version>`, outside dpkg. apt never offers a
newer one, so `apt-updates` cannot see it, and a newer version goes into a directory of its own,
so `restart` sees no replaced file while a program still runs on the old one. The check finds the
nvm directories in every account's home (`<home>/.nvm`) and through the running programs: a
process whose executable is `<dir>/versions/node/v<version>/bin/node` names its directory, also
one outside the homes, and also a version that `nvm uninstall` removed while the program kept
running.

For each line (major version), the newest installed version is compared with the newest release
of that line in nodejs.org's `index.tab`, the list nvm itself reads; pre-releases do not count.
The security releases since the installed version are named (the list's `security` column), and
the end of life comes from the schedule of the Node.js Release working group (`schedule.json` in
`nodejs/Release`). An older installed version of the same line is left over: the section gives
`nvm uninstall` for it when nothing runs on it and no systemd unit names it. Otherwise it names
what still runs on it, says how that moves to the newest version, and gives `nvm uninstall` for
afterwards (see below).

```text
Node.js (nvm): SECURITY UPDATE
  /root/.nvm: Node.js 26 (LTS Lithium, supported until 2029-04-30)
    v26.8.1 installed, v26.14.0 is the newest (released 2026-11-30)
    security releases since v26.8.1: v26.12.1 (2026-10-21), v26.13.1
    (2026-11-10)
    install it:
      . /root/.nvm/nvm.sh && nvm install \
        --reinstall-packages-from=v26.8.1 26
    v26.8.1 in use by: pm2-root.service
  release list from 2026-12-01 12:05:00 +01:00 (nodejs.org)
```

`--reinstall-packages-from` installs the global packages of the old version (pm2 and the like)
into the new one. Installing does not move a running program: a service that starts pm2 or node
from the versioned directory keeps the old version until it is started from the new one, and the
section names it until then, in red while the old version lacks a security release. For a
directory that belongs to another account, the section says so (`install it (as <account>):`),
and the command is run as that account.

### Moving the programs

Once the new version is installed, the section says how each program on the old one moves:

```text
    v26.14.0 (installed) still in use by: pm2-root.service; move them to
    v26.15.0
    security releases since v26.14.0: v26.15.0 (2026-12-07)
    move pm2-root.service and its apps to v26.15.0 (pm2 writes the unit
    anew):
      . /root/.nvm/nvm.sh && nvm use v26.15.0 && pm2 startup systemd -u \
        root --hp /root && systemctl daemon-reload && systemctl restart \
        pm2-root && pm2 restart all --update-env && pm2 save
    after that, remove v26.14.0:
      . /root/.nvm/nvm.sh && nvm uninstall v26.14.0
```

- **A service that `pm2 startup` made** (its `ExecStart` runs `pm2 resurrect`) names the version
  twice: the unit has the versioned `PATH` and `pm2` path, and pm2 keeps each app's environment
  from its first start, `PATH` included, so a restart of the app alone stays on the old version.
  `pm2 startup`, run from the new version, writes the unit anew with its own path and the shell's
  `PATH`, and `restart --update-env` lays the shell's environment over the app's saved one (pm2
  merges the two, so the app's own variables stay; read in pm2 7.1.2). `pm2 save` keeps that for
  the next boot. When pm2 is not installed in the new version, the command installs it first.
  The command is given for a service that runs pm2 as root with `PM2_HOME` in root's home and an
  nvm directory of root; otherwise the section names the steps, because `pm2 startup` needs root
  while the rest runs as the service's account.
- **Another service** is pointed at the new version where its unit files name the old one; the
  section lists those files (drop-ins included) and gives `systemctl daemon-reload && systemctl
  restart <unit>`. If none of them names it, the service takes its Node.js from somewhere the
  check cannot see, and the section says to restart it and check again.
- **A program outside a service** is named with its PID, to be stopped and started again.

`nvm uninstall` is given for after the move, for a version that is still installed. A version that
nothing runs on but that a unit file names (a stopped service, a timer) gets no `nvm uninstall`:
the unit would fail at its next start. The section lists the files instead. Unit files are searched
in `/etc/systemd/system`, `/run/systemd/system`, `/usr/local/lib/systemd/system` and
`/usr/lib/systemd/system`. A line past its end of life moves the same way once a supported LTS line
is installed in the same nvm directory, and is removable then when nothing runs on it.

The two lists are downloaded into `/var/cache/login-warnings` after an apt update when the copy is
older than three hours, by hand when it is older than ten minutes, and at boot or after dpkg only
when there is no usable copy. On a host where something runs `apt update` every few minutes
(PatchMon, for example), that keeps it to eight downloads of each list a day. A failed or unusable
download keeps the old copy and is named; a copy older than two days turns the section orange.
Processes in containers are only counted; their own login-warnings sees them.

| State | Section |
| --- | --- |
| every installed version is the newest of its line | `Node.js (nvm): up to date`, each line with its LTS name and end of life, and what runs on it (green) |
| a newer release without a security fix | `Node.js (nvm): update`, the versions and the `nvm install` command (orange) |
| a security release that the installed or a running version lacks | `Node.js (nvm): SECURITY UPDATE`, the releases with their dates (red) |
| a line past its end of life with a program on it | `Node.js (nvm): END OF LIFE`, with an `nvm install` command for the newest LTS line, or, once that is installed, how the program moves there (red; orange when nothing runs on it) |
| a program still on an older version than the newest installed | `still in use by:`, how it moves (the pm2 commands, the unit files to change, or a restart), then `nvm uninstall` (red while the older version lacks a security release, else orange) |
| an older version that nothing runs on and no unit names | `not in use; remove it:` and `nvm uninstall` (orange) |
| an older version that nothing runs on but a unit file names | `not running, but named in:` and the files, no `nvm uninstall` (orange) |
| a line the list does not have, no schedule, a list older than two days | an extra line (orange, also under `up to date`) |
| no nvm directory with a Node.js | `Node.js (nvm): NOTHING CHECKED` (orange) |
| no release list, and none could be downloaded | `Node.js (nvm): CHECK FAILED` with the downloader's message, then the last successful result (orange); exit status 1 |

The section shows the state when the check last ran. After `nvm install`, and after moving a
program to another version, run `nvm-node-check`.

## failed-units: units that failed

systemd marks a unit as failed when its program exits with an error, is killed by a signal, does
not finish in time, or fails too often in a row (`start-limit-hit`); mount, swap, socket, timer
and the other kinds of unit can fail as well. The state stays until the unit starts again
successfully (by hand, by its timer, or as a dependency), until `systemctl reset-failed` clears
it, or until the next boot. Nothing reports it by itself: a job that a timer starts at night
fails without anyone seeing it, and `systemctl --failed` shows it only to whoever asks.

The check lists every unit of the system manager whose state is `failed`, from
`systemctl list-units --all`, and asks `systemctl show` for each one when it failed (the time of
its last change of state), why (its result, with the exit status or the signal), and what starts
it; for a timer, `systemctl list-timers` gives the next run. A timer job that failed:

```
Failed units: 1
  nightly-report.service
    failed 2026-12-15 02:36:43 +01:00: exit status 2
    started by nightly-report.timer, next run 2026-12-15 03:00:00 +01:00
    see why:
      journalctl -u nightly-report.service -b -e
    start it again:
      systemctl start nightly-report.service
    or clear the state without starting it:
      systemctl reset-failed nightly-report.service
  checked 2026-12-15 02:36:44 +01:00 (live, every time this is shown)
  check again: failed-units-check
```

`journalctl -u <unit> -b -e` opens the unit's journal of this boot at its end, where the failure
is. A unit name with systemd's escapes (`dev-disk-by\x2duuid-...`) is put in single quotes, and
one that starts with a dash (`-.mount`) gets `--` before it, so that the commands can be copied
as they are. A unit whose unit file is gone, that is masked or whose unit file has an error
cannot start, so it gets only `systemctl reset-failed`. The units of users' own managers
(`systemctl --user`) are not listed.

### Asked each time the display is shown

Unlike the other checks, `failed-units` writes no file and does not run at boot, after dpkg or
after apt update: a unit can fail at any time, and a result from the last of those runs would
show an all-clear that is no longer true. `login-warnings show` runs it each time it shows the
display, as the user who logs in. It asks systemd, which takes a few milliseconds and needs no
root; systemd gets 3 seconds for each question, the check 10 seconds in all, and then the display
shows `failed-units: CHECK FAILED` with the reason and goes on.

| State | Section |
| --- | --- |
| no unit has failed | `Failed units: none` and how many units are loaded (green) |
| units have failed | `Failed units: <count>`, each with when and why, what starts it, and the `journalctl`, `systemctl start` and `systemctl reset-failed` commands (red) |
| a failed unit whose unit file is gone, masked or has an error | no `systemctl start`, only `systemctl reset-failed` (red) |
| systemd is not the init system (no `/run/systemd/system`) | `Failed units: NOTHING CHECKED` (orange) |
| `systemctl list-units` fails, does not answer within 3 seconds, or lists no unit at all | `Failed units: CHECK FAILED` with the reason (orange); exit status 1 |

## firmware-updates: firmware from fwupd

fwupd updates the firmware of devices (system firmware, disks, the UEFI Secure Boot databases and
more) from the Linux Vendor Firmware Service (LVFS). Its `fwupd-refresh.timer` runs every hour,
and fwupd fetches the firmware list again once it is a day old and has changed. Nothing installs
firmware by itself, and fwupd's own login message (`/etc/update-motd.d/85-fwupd`) counts only the
updates it can install right now. An update it cannot install shows nothing there: a Secure Boot
dbx update, for one, while fwupd finds no EFI system partition, which is the normal state on a
Proxmox VE host whose `proxmox-boot-tool` keeps the partitions unmounted.

The check asks the running fwupd (`fwupdmgr get-updates --json`, without downloading anything)
and lists every device for which the firmware list has a newer release: the installed and the
newest version, when the newest was released, how many releases lie in between, and the CVEs that
any of them fixes, since installing the newest brings them all. Then either the command, with
"needs a reboot" where fwupd says so, or fwupd's reason why it cannot install it (for a missing
EFI system partition, the page fwupd itself names). On a Proxmox VE host:

```
Firmware updates: 1 (1 security)
  UEFI dbx (Microsoft): 20230501 -> 20260707
    released 2026-07-07 (lvfs release 150556); 5 releases newer than the
    installed one
    fixes CVE-2026-8863, CVE-2025-47827, CVE-2025-3052, CVE-2024-7344
    fwupd cannot install it: Not updatable as UEFI ESP partition not
    detected
    see: https://github.com/fwupd/fwupd/wiki/PluginFlag:esp-not-found
  details: fwupdmgr get-updates
  firmware list from 2026-12-16 08:25:39 +01:00 (lvfs)
  checked 2026-12-17 01:16:34 +01:00 (by hand)
  check again: firmware-updates-check
```

The time of the firmware list is the last time fwupd fetched a changed one; an unchanged list
keeps its time, so it may be days old with nothing wrong. Only beyond 30 days, when fwupd itself
warns, the section names the state of `fwupd-refresh.timer`.

fwupd answers in JSON. The check reads it with a JSON reader written in awk, so that it needs
nothing beyond what every Debian has; Perl's `JSON::PP`, `python3` and `jq` are not always there.
In the tests, `JSON::PP` reads the same answers and must give the same result.

| State | Section |
| --- | --- |
| nothing newer for any device | `Firmware updates: none` and how many devices fwupd could update (green) |
| updates, none of them fixing a CVE | `Firmware updates: <count> (0 security)`, each device with its versions and `fwupdmgr update <device id>` (orange) |
| a pending release fixes a CVE | `Firmware updates: <count> (<n> security)` and `fixes CVE-...` (red) |
| fwupd cannot install an update | `fwupd cannot install it:` and its reason instead of the command (color as above) |
| the firmware list is older than 30 days | an extra line with the state of `fwupd-refresh.timer` and `fwupdmgr refresh` (orange, also under `none`) |
| fwupd has no firmware list, or no remote that downloads one is enabled | `Firmware updates: NOTHING CHECKED` (orange) |
| fwupd does not answer within 60 seconds, fails, or its answer is not JSON | `Firmware updates: CHECK FAILED` with the reason, then the last successful result (orange); exit status 1 |

The section shows the state when the check last ran: at boot, after dpkg and after apt update.
A new release on the LVFS appears after fwupd has fetched the changed list (within a day) and the
next of those runs. After
installing firmware (and the reboot it needs), run `firmware-updates-check`.

## docker-updates: Docker images

apt does not see the images Docker runs, and Docker never checks them for updates by itself. The
check lists every tagged image and the image of every container, asks each image's registry
which image the tag points to now, and lists those with a newer one: the versions where both
sides name one, otherwise when each was built, and the containers that use the image. The
versions are the image's annotation `org.opencontainers.image.version` or its label of that name;
where those are missing or the same on both sides (Microsoft's .NET images carry the version of
their Ubuntu base as label), the variables of the images' environment that end in `_VERSION` and
differ, such as `DOTNET_VERSION`. A container that still runs an older image than its tag (the new
image was pulled, the container not recreated) is listed too. For a Docker Compose project the
section gives the commands for exactly the services concerned, run in the project directory
(`-f` only where compose would not find the file itself, `docker-compose` where the compose
plugin is missing); for other containers `docker pull` and a note to recreate them with the
options they were created with.

Images that no container uses are listed as well, last, one line each, with one `docker image rm`
for all of them: the next container created from one would start the old image. A pulled image
that is the base of such an unused build (see below) shares the build's line. On a host with one
web application and two builds left over from before:

```
Docker image updates: 1, 4 not in use
  mcr.microsoft.com/dotnet/aspnet:11.0: 11.0.0 -> 11.0.1
    local image built 2026-11-10, registry image 2026-12-15
    used by shop-web-1 (compose project shop)
  update compose project shop:
    cd /srv/shop
    docker compose -p shop pull web
    docker compose -p shop up -d web
  not in use:
    php-php84:latest and its base php:8.4-fpm: 8.4.28-fpm-trixie ->
      8.4.29-fpm-trixie
    php-php85:latest and its base php:8.5-fpm: 8.5.13-fpm-trixie ->
      8.5.14-fpm-trixie
  remove them, or update them before they are used again:
    docker image rm php-php84:latest php:8.4-fpm php-php85:latest \
      php:8.5-fpm
  checked 2026-12-18 22:58:35 +01:00 (by hand)
  check again: docker-updates-check
```

It asks the way `docker pull` resolves a tag, without credentials: a HEAD request for the tag's
digest, which Docker Hub does not count as a pull. A tag usually points to an index of images
for several platforms, and an index can move while this host's image stays the same (a new
platform, a rebuilt attestation); so when the digest has moved, the check follows it down to the
image for this host's platform (os, architecture, variant) on both sides and reports an update
only when that one differs. The local side goes through the digest the image was pulled as, which
works with both of Docker's image stores: the containerd store and the older graph drivers
(Debian 13's `docker.io` 26.1, for one). That needs a GET of the index, which Docker Hub
does count; what a digest holds never changes, so the answer is kept in
`/var/cache/login-warnings/docker-updates` and the GET happens once per new digest. The same holds
for the registry image's configuration, which the check reads (a GET of its manifest and one of
the configuration) when the index names no build date, or no version while the local image has
`_VERSION` variables.

The registries are asked after every apt update (once a day, see above) and when the check runs
by hand, within 80 seconds together; a registry that cannot be reached is asked once per run. At
boot and after a dpkg run the check compares with their last answers, and the section says when
those were given; a login never waits for the network. After updating, run `docker-updates-check`.

An image built on the host (no registry digest; with the containerd store, an image docker compose
built under a name of its own, which has a digest too) has no registry of its own to ask. It is
checked through its base images instead: when one has a newer image, the build is listed for a
rebuild, with `docker compose -p <project> build --pull <service>` and `up -d` for a compose
service (the `--pull` fetches the new base). The bases are those BuildKit recorded in the image's
provenance attestation (found on images that `docker compose build` made with Docker 29), which
Docker keeps with the containerd image store; `docker image inspect` does not show it, the check
reads it with `ctr`
(from `containerd.io` or Debian's `containerd`) from containerd's content store. It names every
`FROM` image, also of a build stage, with the digest it had then; a frontend from `# syntax=` is
left out. Without an attestation (the graph drivers, or `--provenance=false`) the base is the
pulled image with the most layers that are the first layers of the build. A base that is tagged
here itself is shown as the base of its builds and, when one of them is in use, no longer counts
as not in use:

```
  php-php84:latest: base image php:8.4-fpm 8.4.28-fpm-trixie ->
    8.4.29-fpm-trixie, rebuild
    base image built 2026-11-19, registry image 2026-12-17
    used by php84-1 (compose project php)
  php:8.4-fpm: 8.4.28-fpm-trixie -> 8.4.29-fpm-trixie
    local image built 2026-11-19, registry image 2026-12-17
    used by no container, base of php-php84:latest
  update compose project php:
    cd /srv/php
    docker compose -p php build --pull php84
    docker compose -p php up -d php84
```

Not checked, and listed as such without turning the section orange: a build whose base is not
known (no attestation and no pulled image it starts with) or is pinned to a digest, a container
created from a digest or an image ID instead of a tag, and an image whose registry wants a login.
The check reads no credentials, neither `/root/.docker/config.json` nor a credential helper; a
private image is therefore not checked.

| State | Section |
| --- | --- |
| every image is current | `Docker image updates: none` and how many images were checked (green) |
| a registry has a newer image for a tag | `Docker image updates: <count>`, each image with its versions or build dates and its containers, then the commands (orange) |
| ... and no container uses the image | a line under `not in use:`, `<n>, <m> not in use` in the title, one `docker image rm` for all of them (orange) |
| a container runs an older image than its tag | `newer local image, not yet used by every container`, `runs an older image`, and `up -d` for it (orange) |
| an image built here whose base has a newer image | `base image <base> <versions>, rebuild`, `build --pull` and `up -d` for a compose service, `docker build --pull` for other containers; when no container uses it, a line under `not in use:` (orange) |
| a base image tagged here | `base of <build>` with its own entry; not counted as not in use while one of its builds is in use; on the line of its build (`and its base`) when that build is not in use either |
| a build whose base is not known or pinned to a digest, a container created from a digest or an image ID, a registry that wants a login | listed under `not checked:`, the color unchanged (green when all else is current) |
| a registry cannot be reached, limits pulls (HTTP 429), no longer has the tag, answers with an error; registries not asked yet or out of time | listed under `not checked:` with the reason; `Docker image updates: none found, <n> not checked` (orange) |
| Docker is not installed, or neither `curl` nor GNU `wget` | `Docker image updates: NOTHING CHECKED` (orange) |
| `docker` does not answer within 60 seconds or fails, or its answer cannot be read | `Docker image updates: CHECK FAILED` with the reason, then the last successful result (orange); exit status 1 |

## Requirements

- Debian or a derivative with systemd, dpkg and apt
- `wget` or `curl` (on a minimal installation: `apt install wget`)
- for `pg-collation`: PostgreSQL installed locally, from the Debian or PGDG packages or bundled
  with the GitLab Linux package, or in a Docker container with `psql` inside (see above)
- for `ssh-password`: the OpenSSH server (`openssh-server`, which brings the `ssh` client the
  check uses)
- for `zvol-links`: OpenZFS (`zfsutils-linux`, which brings the `zvol_id` the check uses)
- for `nvm-node`: access to `nodejs.org` and `raw.githubusercontent.com` over HTTPS
- for `firmware-updates`: fwupd (`fwupd`), with its `fwupd-refresh.timer` downloading the firmware
  list
- for `docker-updates`: Docker (`docker`), `curl` or GNU `wget`, and access to the image
  registries over HTTPS; for the base images of builds with the containerd store, `ctr`

## Installation

Every version is published as a GitHub release with an archive `login-warnings.tar.gz` that
holds only what a server needs. All commands are run as root.

```bash
wget -qO- https://github.com/MarcFauser/login-warnings/releases/latest/download/login-warnings.tar.gz | tar -xz -C /usr/local/src
```

```bash
bash /usr/local/src/login-warnings/install.sh
```

The installer copies the files into place, switches on the checks that fit, and prints the
installed version, the checks and their results.

## Update

```bash
login-warnings update
```

It downloads the latest release, shows the CHANGELOG sections since the installed version,
puts the release in place of `/usr/local/src/login-warnings` and runs its `install.sh`. If the
installed version is the latest one, or newer, it changes nothing.

You see at login when an update is due. After every apt update and when run by hand,
`login-warnings` asks GitHub which release is the latest (it reads the redirect of
`/releases/latest`, downloads nothing) and keeps the answer in
`/var/lib/login-warnings/latest-release`. The frame then names the installed version at the
top, a newer release in an orange section, and at the bottom when the latest release was last
checked:

```
----- login-warnings v11.2.0 -------------------------------------------
Package updates: none
  lists from 2026-12-11 19:56:24 +01:00 (24 h ago)
  checked 2026-12-12 20:52:51 +01:00 (by hand)
  check again: apt-updates-check

Restart needed: none
  no program of 32 processes uses a replaced file
  checked 2026-12-12 20:52:53 +01:00 (by hand)
  check again: restart-check

login-warnings: v11.3.0 available
  installed: v11.2.0
  update: login-warnings update

Checks: 2 green, 0 orange, 0 red
----- latest release checked 2026-12-12 20:52:53 +01:00 ----------------
```

A login itself never goes online. If GitHub cannot be reached, the old answer stays and the
date at the bottom shows its age.

Servers installed before 3.2.0 have no `update` yet: remove the old source folders once
(`/usr/local/src/login-warnings`, `/usr/local/src/login-warnings-main`, and from the time the
repository was called `pg-collation-check`, `/usr/local/src/pg-collation-check` or
`/usr/local/src/pg-collation-check-main`) and run the two lines of the installation.
`install.sh` removes what 1.x and 2.x installed under other names.

To see which version is installed:

```bash
login-warnings --version
```

## Uninstall

```bash
systemctl disable --now login-warnings.service login-warnings-zvol-repair.service
rm -f /etc/systemd/system/login-warnings.service /etc/systemd/system/login-warnings-zvol-repair.service \
      /etc/dpkg/dpkg.cfg.d/login-warnings /etc/apt/apt.conf.d/80login-warnings \
      /etc/profile.d/login-warnings.sh /usr/local/sbin/login-warnings \
      /usr/local/sbin/apt-updates-check /usr/local/sbin/ssh-password-check \
      /usr/local/sbin/restart-check /usr/local/sbin/zvol-links-check \
      /usr/local/sbin/nvm-node-check /usr/local/sbin/failed-units-check \
      /usr/local/sbin/firmware-updates-check /usr/local/sbin/docker-updates-check \
      /usr/local/sbin/pg-collation-check /usr/local/sbin/pg-collation-fix
rm -rf /etc/login-warnings.d /run/login-warnings /var/lib/login-warnings /var/cache/login-warnings \
       /usr/local/src/login-warnings
systemctl daemon-reload
```

Removing `/etc/apt/apt.conf.d/80login-warnings` also stops the daily refresh of the package
lists.

## Adding a check

A check is a command `/usr/local/sbin/<check>-check` that accepts `--quiet` and
`--trigger boot|dpkg|apt|manual`, writes its result to `/run/login-warnings/<check>` and keeps
any helper files as `/run/login-warnings/.<check>.*`. The result is one section: a title line
`<Title>: <STATE>`, the details indented by two spaces, every line below 80 columns, one colour
for the whole section, and always the time of the check. `login-warnings enable <check>`
registers it.

A check whose result can change at any time without a package change, like `failed-units`, can
be a live check instead: it takes no options, writes nothing, prints its section to standard
output, works without root and answers within a few seconds. Its name goes into `LIVE_CHECKS` in
`login-warnings`, which then runs it in `show` and leaves it out of the runs at boot, after dpkg
and after apt update.

## Development

All files except the Windows launchers (`*.cmd`) must keep LF line endings. Git does not
convert line endings in this repository (`* -text` in `.gitattributes`), so a file saved with
CRLF on Windows would be committed that way: a script fails on the server with
`/bin/bash^M: bad interpreter`, and in the systemd unit or the dpkg hook line the CR becomes
part of the command.

On the machine you commit from, activate the guard once after cloning: double-click
`install-git-hooks.cmd` on Windows, or run `pwsh ./install-git-hooks.ps1`. It copies
`_git_hooks/pre-commit` into `.git/hooks`, which git does not version. The hook refuses a
commit that contains a file with CRLF line endings (except `*.cmd`), and one without a new
version section in `CHANGELOG.md` and a matching `VERSION` in `login-warnings`. None of these
files is needed on the servers.

Releases are made by `.github/workflows/release.yml` on every push to `main`: if the newest
version in `CHANGELOG.md` has no release yet, it tags the pushed commit `v<version>`, builds
`login-warnings.tar.gz` with `git archive` (the files marked `export-ignore` in
`.gitattributes` stay out) and uses the version's CHANGELOG section as the release notes.

## License

[MIT](LICENSE)
