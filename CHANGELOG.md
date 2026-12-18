# Changelog

All notable changes to this project are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project
uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [11.3.0] - 2026-12-18

### Changed

- `docker-updates` lists the outdated images that no container uses last, one line each under
  `not in use:`, with one `docker image rm` for all of them, instead of an entry with dates and
  `used by no container` and a `docker pull` and `docker image rm` for each. A pulled image that
  is the base of such an unused build shares the build's line (`php-php84:latest and its base
  php:8.4-fpm: ...`). The title counts the two apart: `Docker image updates: 1, 4 not in use`.
  On a host with one update in use and two old builds with their bases, 19 lines instead of 36.

### Added

- `docker-updates` takes the versions from the variables of the images' environment that end in
  `_VERSION` (`DOTNET_VERSION`, `PHP_VERSION`) where the annotation and the label name none or the
  same on both sides: Microsoft's .NET images carry their Ubuntu base's version as label and no
  annotation, and showed "newer image in the registry"; now `11.0.0 -> 11.0.1`. Variables that
  change differently are named. An image built here is compared with its base through its own
  environment, which it has from the base. The registry's answer is kept in the cache under a new
  line type; a cache of 11.2.0 stays valid, and its old lines are asked again.

## [11.2.0] - 2026-12-18

### Added

- The display ends with a line that counts the checks by the color of their section, right
  above the closing line: `Checks: 7 green, 1 orange, 1 red`, each number in its color when it is
  above 0 (a section without one of the three colors adds `, <n> other`). In a small window the
  first sections scroll out of sight; this line still says whether something is red or orange.
  A check without a result and a live check that fails count as orange, as their sections are;
  the section about a newer login-warnings release is no check and is not counted.

## [11.1.0] - 2026-12-18

### Added

- `docker-updates` checks images built on the host through their base images: when a base has a
  newer image in its registry, the build is listed for a rebuild ("base image php:8.4-fpm
  8.4.28 -> 8.4.29, rebuild"), with `docker compose -p <project> build --pull <service>` and
  `up -d` for a compose service, `docker build --pull` and a note to recreate for other
  containers, and `docker image rm` as the other choice for a build no container uses. The bases
  are the images BuildKit recorded in the build's provenance attestation (SLSA v1 or v0.2), which
  Docker keeps with the containerd image store and which the check reads with `ctr` from
  containerd's content store; a `# syntax=` frontend is left out, a base pinned to a digest is
  named but not checked. Without an attestation (the graph drivers, or provenance switched off)
  the base is the pulled image with the most layers that are the first layers of the build. A
  base image that is tagged here itself is shown as the base of its builds, and when one of those
  is in use it no longer counts as not in use: the rebuild pulls it. Until now a build was only
  "built here, not checked".
- A tag is asked once per run, also when it is a local image and a base at the same time.

## [11.0.0] - 2026-12-18

### Added

- New check `docker-updates`, registered where Docker is installed: the Docker images whose
  registry has a newer image for the tag, used by a container or not (an unused one is marked
  "used by no container", with `docker pull` and `docker image rm` for it), and containers that
  still run an older image than their tag (pulled, but not recreated). Each with its versions (from
  the image annotations or labels, when both sides name one) or build dates, the containers that
  use it, and the commands: for a Docker Compose project `docker compose -p <project> pull` and
  `up -d` for exactly the services concerned, run in the project directory (with `-f` where compose
  would not find the file itself; `docker-compose` where the plugin is missing), for other
  containers `docker pull` and a note to recreate them. Orange for updates and for images it could
  not check (registry not reachable, pull limit, tag gone, an error), green when everything is
  current; images built on the host, containers created from a digest or an image ID and registries
  that want a login are listed as not checked.
- It compares the way `docker pull` resolves a tag, anonymously: a HEAD request for the tag's
  digest (Docker Hub does not count it as a pull), and when the digest moved, the image of this
  host's platform on both sides, so a new index that leaves this platform's image unchanged is no
  update. The local side goes through the digest the image was pulled as, which works with both
  image stores (containerd and the older graph drivers, where Docker 26 has no platform
  descriptor). What a digest holds never changes and is kept in
  `/var/cache/login-warnings/docker-updates`, so a GET (which Docker Hub counts) happens once per
  new digest. The registries are asked after apt update and by hand, within 80 seconds; at boot
  and after dpkg the check compares with their last answers and says when they were given.
- Needs `curl` or GNU `wget`; registry answers are read with the JSON reader in awk that
  `firmware-updates` uses.

## [10.1.0] - 2026-12-17

### Added

- `restart` tells which kernel boots next on a host where `proxmox-boot-tool` keeps the kernels
  on ESPs without a pin; until now it said "which one boots next is not known" there, so a reboot
  flag that Proxmox VE's kernel hook had set for an older kernel stayed "not judged" and the
  section offered no `restart-check --clear-reboot-flag`. Without a pin the boot loader on those
  ESPs starts the newest kernel: systemd-boot (`default proxmox-*`) unless `bootctl` set a
  one-shot or default entry, which counts then, and GRUB when `GRUB_DEFAULT` is 0. The check reads
  this without mounting an ESP, from the boot loader's EFI variables (`LoaderInfo`,
  `LoaderEntryOneShot`, `LoaderEntryDefault`) and from `/etc/default/grub` and its `grub.d`; with
  another `GRUB_DEFAULT` it stays not known.

## [10.0.1] - 2026-12-17

### Fixed

- `firmware-updates` warned about a firmware list older than two days, which an unchanged list
  reaches without anything being wrong: fwupd fetches the list again only once it is a day old,
  and when its signature has not changed it keeps the old list and its time. The warning now comes
  at 30 days, where fwupdmgr itself warns, with the time taken from fwupd's own answer (`Mtime` of
  the remote) instead of the files in its metadata directory.

## [10.0.0] - 2026-12-17

### Added

- New check `firmware-updates`, registered where fwupd is installed: the firmware updates fwupd
  knows of, each with the installed and the newest version, when it was released, how many
  releases lie in between, the CVEs all of them fix, and either `fwupdmgr update <device>` (with
  "needs a reboot" where fwupd says so) or fwupd's reason why it cannot install it. fwupd's own
  login message counts only updates it can install right now; an update it cannot install, such
  as a Secure Boot dbx update while the EFI system partition is not mounted (as with
  proxmox-boot-tool), showed nothing at login and is listed here. Red when a pending release fixes
  a CVE, orange for other updates and for a firmware list older than two days, green when nothing
  is newer. Runs at boot, after dpkg and after apt update; it asks the running fwupd and downloads
  nothing (fwupd refreshes its list itself, hourly).
- fwupd answers in JSON, which the check reads with a JSON reader in awk, so that it needs nothing
  beyond what every Debian has.

## [9.0.0] - 2026-12-15

### Added

- New check `failed-units`: the systemd units in the state "failed", in red, each with when it
  failed and why (exit status, signal, timeout, started too often, out of memory and the other
  results systemd records), what started it (for a timer, its next run), and the commands that
  show why (`journalctl`), start it again and clear the state (`systemctl reset-failed`). A unit
  whose unit file is gone, masked or broken gets no start command. Registered wherever systemd is
  the init system.
- Live checks: `failed-units` writes no file and does not run at boot, after dpkg or after apt
  update, because a unit can fail at any time, a timer's job at night for example, and a result
  from the last of those runs would show an all-clear that is no longer true. `login-warnings
  show` runs it each time it shows the display, as the user who logs in (it asks systemd, a few
  milliseconds, no root needed). A live check that does not finish within 10 seconds or prints
  nothing gets a `CHECK FAILED` section, so the display never hangs and never leaves it out
  silently. `login-warnings enable` shows its section at once as well.

### Changed

- The example display at the top of the README is a real one of 9.0.0.

## [8.2.1] - 2026-12-12

### Changed

- README brought up to date: the introduction names all six checks, the `restart` row of the
  overview names the reboot flag and kernel packages in a container, and both example displays
  (at the top and under Update) are real displays of 8.2.0 and 8.1.0 instead of 4.0.0 and 3.3.0.
  On a server only the version number changes.

## [8.2.0] - 2026-12-12

### Added

- `nvm-node` says how a program on an older Node.js moves to the newest installed one, and gives
  `nvm uninstall` for the old version afterwards. Until now it only said "move them to", and
  `nvm uninstall` came only once nothing ran on the old version. For a service that `pm2 startup`
  made: the command that writes the unit anew from the new version (`pm2 startup`), restarts the
  pm2 daemon, restarts the apps with `--update-env` so that they leave the `PATH` pm2 kept from
  their first start, and saves the list (installing pm2 into the new version first if it is
  missing). For another service: the unit files that name the old version and the restart. For a
  program outside a service: its PID. A line past its end of life moves the same way once a
  supported LTS line is installed.

### Changed

- An older version that nothing runs on but that a systemd unit file names (a stopped service)
  no longer gets `nvm uninstall`: the unit would fail at its next start. The files are listed
  instead.

## [8.1.0] - 2026-12-10

### Changed

- A kernel package installed in a container is reported as one to remove, in orange under
  `Restart needed: none`, instead of a neutral note: it is never booted and only takes space and
  updates. The `apt purge` command comes from apt's simulation of purging the packages that own
  the kernel images, so it names everything apt would remove, and what goes along without being a
  kernel package (on an LXC guest: `wireguard`, which requires a kernel module package) is named
  in a line of its own. When apt would install another kernel instead, there is no command.

## [8.0.1] - 2026-12-10

### Fixed

- `restart` showed `Restart needed: kernel` for good in a container that has a kernel package
  installed: `uname -r` names the host's kernel there, and the check compared it with the
  container's own kernels in `/boot`, which no reboot of the container ever starts (seen on an
  LXC guest of Proxmox VE with `linux-image-rt-amd64`, also after a reboot). A container, told by
  `systemd-detect-virt --container` or else by `container=` in PID 1's environment, now skips
  the kernel comparison, and its kernels are named in a line of their own as never booted. A
  reboot flag that names a kernel package is wrong in a container.

## [8.0.0] - 2026-12-01

### Added

- A new check, `nvm-node` (`nvm-node-check`): Node.js installed with nvm, which apt does not
  see. Per line (major version) of every nvm directory (`<home>/.nvm` of each account, and the
  directory of every running node of nvm), the newest installed version against the newest
  release in nodejs.org's `index.tab`, the security releases it lacks, and the end of life from
  the Node.js release schedule; red for a missing security release or a line past its end of life
  with a program on it. It names the programs that run on each version (their systemd service),
  also on a version `nvm uninstall` removed meanwhile, gives
  `nvm install --reinstall-packages-from=<installed> <line>` and `nvm uninstall` for versions
  left over, as commands that can be copied in one piece. Both lists are kept in
  `/var/cache/login-warnings` and downloaded after an apt update when older than three hours, by
  hand when older than ten minutes, at boot or after dpkg only when missing.
- `install.sh` switches the check on where nvm has installed a Node.js.

## [7.3.0] - 2026-11-30

### Added

- `restart` shows the reboot flag (`/run/reboot-required`) that update tools and monitoring read,
  with the packages it names (`/run/reboot-required.pkgs`) and a verdict: a kernel package is
  right when a reboot starts another kernel or a new build, wrong when the boot loader starts the
  running kernel again; `dbus` is right when a running `dbus-daemon` uses a replaced file. A kernel
  that only a reboot starts makes the flag right, whatever it names; other packages are not
  judged. Proxmox VE's kernel hook sets the flag for any kernel whose release is not the running
  one, also an older one, so a host on an opt-in kernel series got it with every update of the
  default series. A flag turns the section orange.
- `restart-check --clear-reboot-flag` removes the flag when it is wrong for every package it
  names, checked again at that moment, with no dpkg running and the flag unchanged during the
  check; otherwise it says why and exits with status 1. The section offers the command where it
  applies.

## [7.2.0] - 2026-11-29

### Added

- `restart` names a newer kernel that only a reboot starts (`Restart needed: kernel`, with
  the running kernel and the one a reboot starts). It reads what the boot loader starts next:
  GRUB's `next_entry`, default or `saved_entry`, resolved in `grub.cfg` to the entry's kernel, or
  the pins of `proxmox-boot-tool` where it keeps the kernels on ESPs. A boot loader set to an
  older kernel than the newest gets a warning line of its own. On x86 a kernel rebuilt under the
  same name, as Debian's kernel updates are, counts as well (the version string in the image, as
  `needrestart` reads it). A kernel from a security archive turns the section red.

## [7.1.0] - 2026-11-26

### Added

- `pg-collation` checks PostgreSQL in Docker containers. It finds them by their server process
  and its cgroup, whatever the image, and queries them with `docker exec` and `psql` as the user
  the official `postgres` image makes superuser (`POSTGRES_USER`, `POSTGRES_USER_FILE`, `PGUSER`,
  else `postgres`). A container's own glibc counts, not the host's. At boot the check runs after
  `docker.service` and waits up to 60 seconds for the containers of its last run to answer.
  `pg-collation-fix --docker <container>` rebuilds the indexes in one. `install.sh` switches the
  check on where PostgreSQL runs in a container.
- Any other PostgreSQL server on the host (podman, a cluster in a unit of its own) is named in
  the section as not checked, and the section turns orange. Before, a host whose PostgreSQL ran
  only in Docker had no `pg-collation` section at all. Guests of the host (LXC) are left to their
  own check.

## [7.0.1] - 2026-11-26

### Fixed

- Under systemd, which runs services with SIGPIPE ignored, the run at boot logged
  `grep: write error: Broken pipe` on Proxmox VE hosts since 5.0.5: two lookups in
  `apt-updates-check` wrote into one `head -n 1`, and the second wrote after `head` had quit.
  The result was right. Every reader in the scripts that stopped before the end of its input
  (`head`, `grep -q`, `awk` with `exit`, a loop left early) now reads to the end (`sed -n 1p`,
  `grep ... >/dev/null`, a flag in `awk`), so that no writer meets a closed pipe, however much it
  writes.

## [7.0.0] - 2026-11-25

### Added

- A new check, `zvol-links` (`zvol-links-check`): ZFS volumes without a link in `/dev/zvol`.
  udev creates these links at boot and sometimes fails on one ("Failed to process device,
  ignoring: Unknown error 512") without trying again; Proxmox VE then waits 300 seconds and
  refuses to start the VM. Red with `udevadm trigger` and `qm start` commands for exactly the
  affected volumes; orange when the repair at boot brought links back, with the volumes and
  udev's message; the last repair of an earlier boot stays listed. Which volumes need a link
  follows `zvol_wait`'s rule.
- `login-warnings-zvol-repair.service` repairs this at boot, before Proxmox VE starts its guests:
  it waits until udev is idle, re-triggers udev for every volume whose zd device exists but has
  no link (at most three times each, for at most 60 seconds), and records what it did in
  `/var/lib/login-warnings/zvol-links-repair`. `install.sh` switches the check on where ZFS has
  volumes and enables the unit wherever ZFS is installed; the unit runs only while the check is
  switched on.

### Changed

- `login-warnings.service` runs after the repair, so that the section at boot shows it.

## [6.1.0] - 2026-11-25

### Added

- `restart` turns red when a replaced file came with a security update: the package that owns
  its path now (`dpkg -S`, in both spellings on a merged `/usr`, and as `<name>.so.*` for a
  library with a new file name) has its installed version from a security archive. The section
  names those packages. Only files of processes counted here, not of containers.
- With systemd itself or a service that should not be restarted on the fly among them, the
  section says first that a reboot covers all of this.

### Changed

- The lists of careful services, users, VMs and other programs stand on their own lines below
  their heading, like the services, so that a long list does not wrap into what looks like the
  next item.

## [6.0.0] - 2026-11-25

### Added

- A new check, `restart` (`restart-check`): running programs that still use files an update has
  replaced, usually libraries. It reads the executable mappings in `/proc/<pid>/maps`, as
  needrestart does, and assigns each process by its cgroup: services, with a `systemctl
  try-restart` command for exactly those; services that should not be restarted on the fly
  (dbus, systemd-logind, networking and others, from the lists of needrestart and checkrestart),
  apart from the command; systemd itself (`systemctl daemon-reexec`); logged-in users; Proxmox
  VE VMs. Processes in containers are only counted. `--details` lists every process with its
  files. `install.sh` switches it on everywhere.

## [5.1.0] - 2026-11-23

### Added

- `apt-updates` names the packages that `apt autoremove` would remove, in orange, with an
  `apt remove` command for exactly those. Most of them still have a source and were reported
  nowhere: on a Proxmox VE host apt offered to autoremove an old kernel that the repository
  still has, while the section said "none". Packages without a source are listed once, as in
  use or left over. They are removed, not purged, so that the next check judges the config files
  they leave like those of any removed package. A failed simulation is a failed check.

### Changed

- The README says that the rules for removed packages read only shell commands in a `postrm`;
  a Proxmox VE kernel's Perl `postrm` shows them nothing.

## [5.0.5] - 2026-11-19

### Fixed

- `apt-updates` asked dpkg about a path only as a removed package's `postrm` spells it. On a
  merged `/usr`, dpkg knows a file only under the name its package recorded, so a `postrm`
  that deletes `/lib/...` of a file an installed package recorded as `/usr/lib/...` could be
  listed as one whose config files can go. Paths below `/bin`, `/sbin`, `/lib`, `/lib32`,
  `/lib64` and `/libx32` are now asked in both spellings, where these are links into `/usr`.
- A variable that a `postrm` sets once, unindented and to a fixed value, is now put in before
  its paths are read. A kernel's `postrm` deletes `/lib/modules/$version/...`, its own module
  directory; read up to the variable it stood for everything below `/lib/modules/`, where the
  installed kernels keep their modules, and with both spellings every removed kernel would
  have had to stay. A variable set again, or by a `for` loop or `read`, stays a pattern.

## [5.0.4] - 2026-11-18

### Fixed

- `apt-updates` resolved each file of a package without a source before comparing it with the
  files processes map, links included. A link to another package's library, like
  `libatomic.so` in an old `libgcc-10-dev`, made the old package in use, and with it every
  package that depends on it: on one server 43 compilers and libraries from Debian 8 to 11
  were red. Only the directories are resolved now (`/lib` is `/usr/lib`).
- A dependency on a package without a source made it in use even when an installed package
  with a source provides it (`libgcc1`, provided by `libgcc-s1`). A dependency now counts only
  when no installed package with a source meets it, by name or as something it provides; 5.0.2
  did this for alternatives only.
- A removed package whose `postrm` deletes a link to a file of an installed package was listed
  as one whose config files can go. `pgdg-keyring` deletes
  `/etc/apt/trusted.gpg.d/apt.postgresql.org.gpg`, the link to `postgresql-client-common`'s key
  through which apt trusts the PostgreSQL repository; it now must stay.

## [5.0.3] - 2026-11-18

### Fixed

- `apt-updates` read a path in a `postrm` up to the first variable, so `rm
  /etc/nginx/modules-enabled/$to` became the directory `/etc/nginx/modules-enabled/`, which
  nginx-common owns, and six `libnginx-mod-*` packages that delete only their own links there
  were listed as config files that must stay. Such a path now stands for what lies below its
  beginning: dpkg -S gets it as a pattern, and the ucf registry is searched by its beginning.
- The comment above the rules and the README say that the check cannot see a `postrm` that
  deletes data no package owns, such as a database.

## [5.0.2] - 2026-11-18

### Fixed

- `apt-updates` counted every member of an alternative in a dependency as needed. With
  `python3.13` depending on `media-types | mime-support` and `media-types` installed, a left
  over `mime-support` showed as in use (red), and with it the Python 3.11 libraries that depend
  on it, and the `apt purge` command left them out. A member now counts only when no other
  member is installed with a source, by name or as something such a package provides.

## [5.0.1] - 2026-11-18

### Fixed

- README and HISTORY said that all three rules for config files that must stay came from real
  servers. Two did (a unit switched off, a file registered with ucf); the third, a conffile
  that another installed package owns, is a precaution that no server has shown. The README
  now also says how to bring such a file back after a purge (`--force-confmiss`). The scripts
  are unchanged.

## [5.0.0] - 2026-11-18

### Added

- `apt-updates` names the config files of removed packages (dpkg state `rc` or `ic`), split
  into those that can go and those that must stay, each with the reason: purging it would
  switch off a systemd unit that an installed package ships, or delete a file that an installed
  package owns or has registered with ucf, or a conffile that another installed package owns.
  Config files that must stay do not change the colour; those that can go make it orange.
- When something can go, the section ends with an `apt purge` command naming exactly those
  packages, split over several lines when it is long, without `-y`.

### Changed

- Installed packages that no source offers are split into those in use and those left over.
  In use (red, as before): a running process maps one of their files, they ship an enabled or
  active systemd unit, they are the running kernel or one apt keeps, or an installed package
  depends on them, directly or through a package in use. Left over (orange): nothing of that,
  and apt's simulated purge of them takes nothing else along. Only the leftovers go into the
  command.

## [4.3.0] - 2026-11-16

### Changed

- `apt-updates` shows pending updates in orange instead of the terminal's normal colour, and
  security updates in red (index 196 of the 256-colour palette) instead of orange. Installed
  packages that no package source offers are red as well, as they get no security updates.
  A problem with the package lists without any update stays orange, `none` stays green and
  `CHECK FAILED` stays orange.

## [4.2.1] - 2026-11-15

### Fixed

- `apt-updates` no longer reports the fallback kernel that apt keeps when no package source
  offers it any more. It follows apt's own rule: apt keeps the booted kernel and the newest
  ones, `APT::NeverAutoRemove::KernelCount` in all (2, and never fewer), together with their
  packages named in `APT::VersionedKernelPackages` (`linux-headers-<uname>` and the like).
  Older kernels are still reported, and so is the newest one, because a newest kernel without
  a source means the kernel gets no updates. With `APT::Protect-Kernels "false"` apt keeps
  none, and every kernel without a source is reported.

## [4.2.0] - 2026-11-15

### Added

- `apt-updates` names installed packages whose installed version no package source offers
  any more: after a source file was removed or emptied, or for a package installed from a
  `.deb` file. They get no updates, security updates included, and `apt-get dist-upgrade`
  does not mention them, so the section said `none` in green. Now it turns orange, lists them
  and shows `apt-cache policy <package>`. The check asks `apt-cache policy` about every
  installed package, without locking and without writing apt's cache files; if that or
  `dpkg-query` fails, the section shows `CHECK FAILED` with the last successful result, as it
  does when the simulation fails.

### Fixed

- Wrapped lines of `apt-updates` could reach 80 columns, and 82 in the last successful result
  that a failed check repeats with four more columns: the wrap width did not count the
  indentation. Every line now stays below 80, also there.

## [4.1.0] - 2026-11-15

### Changed

- `ssh-password` shows the command to copy, not only a description, when password login is
  on and writing `/etc/ssh/sshd_config.d/10-key-only.conf` switches it off: the file does not
  exist yet and sshd would read it before the setting that says yes (sshd's default, a line
  below the `Include`, or a file that sorts after it, such as `50-cloud-init.conf`). The
  command is split with backslashes, so every line stays below 80 columns. Where the file
  would not help, the section names what to change instead: the file itself when it exists,
  the line that sshd reads first, `/etc/ssh/sshd_config` when no `Include` reads the file, or
  the Match block that sets the value. sshd's debug output says where it reads each file and
  setting.

### Fixed

- `ssh-password` never named the file and line of a `PasswordAuthentication yes` and never
  listed Match blocks on a real server: sshd ends the lines it logs to stderr with CR LF, so
  its debug output read "yes" as "yes" plus CR. A `yes` set in a file showed as "set by a
  Match block", and the list of Match blocks stayed empty. The CR is removed first, also from
  sshd's message when `sshd -T` fails. Found on the first run of 4.1.0 against a real sshd;
  the tests had used debug output captured without the CR.

## [4.0.1] - 2026-11-14

### Fixed

- `ssh-password` reported `CHECK FAILED` although sshd had answered: the `ssh` client ends its
  messages on stderr with CR LF, and the line `Permission denied (publickey).` did not match
  with the CR at its end. The CR is removed before the line is read. Found on the first run on
  a real server; 4.0.0 was never released.
- When sshd gives no list of methods, the section says so ("no list of authentication methods
  from sshd at …") instead of "did not answer", which was wrong when it had answered.

## [4.0.0] - 2026-11-14

### Added

- A third check, `ssh-password`: it warns when the SSH server lets anyone log in with a
  password. It asks the running sshd on its local address which authentication methods it
  offers (the "none" request every client sends first; nothing logs in) and compares that with
  the configuration on disk (`sshd -T` for the same connection). Password login counts as on
  when sshd offers `password` or `keyboard-interactive`. States: `OFF` (green); `ON` with the
  file and line the setting comes from, or "sshd's default", and how to allow keys only;
  `ON` with "the configuration on disk allows keys only, but sshd still runs with the old
  one"; `ON AFTER RESTART` when only the configuration on disk allows passwords; `CHECK
  FAILED` with the last successful result; `NOTHING CHECKED` without an SSH server. Match
  blocks are evaluated only for root from the local address, so the section lists them.
- `install.sh` registers `ssh-password` when `sshd` is installed.

### Changed

- `login-warnings.service` starts after `ssh.service` and `ssh.socket`, so the check finds
  sshd listening at boot.

## [3.4.1] - 2026-11-13

### Fixed

- `apt-updates` no longer reports a finished apt update as "reached no repository or did not
  finish" when the clock was set back while it ran. It compared the times of the start and
  success stamps; after a reboot, an apt update started by another service at boot finished
  while NTP set the clock back by 0.6 seconds, so the success time lay one second before the
  start time. The start hook now leaves a marker in `/var/lib/login-warnings` that the success
  hook removes, and the check goes by the marker. `install.sh` carries over an unfinished apt
  update recorded by an older version.

## [3.4.0] - 2026-11-13

### Added

- `pg-collation` also checks the PostgreSQL bundled with the GitLab Linux package. It runs as
  `gitlab-psql` under `/var/opt/gitlab`, outside `pg_lsclusters`, so the check could not see
  it; it reaches it through `gitlab-psql` now. It is included when runit supervises it and it
  runs; at boot the check waits up to 60 seconds for it to answer, and
  `login-warnings.service` starts after `gitlab-runsvdir.service`.
- `pg-collation-fix --gitlab` rebuilds the affected databases of GitLab's PostgreSQL, as root
  and with the statement timeout turned off. It refuses while other GitLab services run. A
  mismatch there shows GitLab's procedure: `gitlab-ctl stop && gitlab-ctl start postgresql`,
  the fix, `gitlab-ctl start && pg-collation-check`.
- `install.sh` registers `pg-collation` also when only GitLab's PostgreSQL is there.

### Changed

- The OK section of `pg-collation` names the clusters it checked (`clusters: port 5432,
  GitLab`). With no running cluster it shows `NOTHING CHECKED` in orange instead of `OK`.
- `CHECK FAILED` names the cluster (`could not query: port 5432, GitLab`) instead of a port list.
- The Debian/PGDG part of the check runs only where the user `postgres` and `psql` exist;
  before, a host without them was asked on port 5432 and failed.

## [3.3.2] - 2026-11-12

### Changed

- Versions are shown as `vx.y.z` wherever a person reads them: the frame
  (`----- login-warnings v3.3.2 ---`), `login-warnings: v3.4.0 available` / `installed:`,
  `login-warnings --version`, the messages of `login-warnings update`, the installer and the
  title of the GitHub releases. Files that hold the version for programs (`VERSION=` in
  `login-warnings`, `/var/lib/login-warnings/latest-release`) and the headings of this file keep
  the bare number.
- The note for a missing apt update record says "no apt update recorded yet" instead of naming
  the major version.

## [3.3.1] - 2026-11-12

### Fixed

- The release archive no longer unpacks group-writable files (664/775): the workflow runs
  `git archive` with `tar.umask` 0022 instead of git's default 0002, so the files in
  `/usr/local/src/login-warnings` get 644/755. The installed files were not affected;
  `install.sh` sets their modes itself.

## [3.3.0] - 2026-11-12

### Added

- Self-check: after every apt update and when run by hand, `login-warnings` reads the latest
  release from the redirect of `/releases/latest` (curl or wget, 10 seconds at most, nothing is
  downloaded) and keeps it in `/var/lib/login-warnings/latest-release`. A newer release shows
  as an orange section `login-warnings: <version> available` with `login-warnings update`.

### Changed

- The frame names the installed version at the top (`----- login-warnings 3.3.0 ---`) and at
  the bottom when the latest release was last checked, or that it never was.

## [3.2.0] - 2026-11-12

### Added

- GitHub releases: `.github/workflows/release.yml` publishes every new version on push to
  `main` as release `v<version>` with the archive `login-warnings.tar.gz` (only the files a
  server needs) and the version's CHANGELOG section as release notes.
- `login-warnings update`: downloads the latest release with wget or curl, shows the CHANGELOG
  sections since the installed version, replaces `/usr/local/src/login-warnings` and runs its
  `install.sh`. It changes nothing when the installed version is the latest or newer.

### Changed

- The README installs from the latest release into `/usr/local/src/login-warnings` instead of
  a git clone or the archive of `main`, so a server gets a published version, and needs neither
  git nor the branch.

## [3.1.0] - 2026-11-12

### Changed

- The login display is framed: `----- login-warnings -----` above, a line of dashes below,
  one section per check with an empty line between them.
- Every check writes one section: a title line with the state (`Package updates: 3 (0
  security)`, `PostgreSQL collation: OK`, `VERSION MISMATCH`, `CHECK FAILED`), the details
  indented by two spaces, and every line below 80 columns, instead of one long line that the
  terminal wrapped. A failed check indents its last successful result below it.
- The collation mismatch is no longer a separate banner with `====` lines but a section like
  the others; a newer glibc on disk is shown as `(glibc on disk: 2.41)` behind the database.
- A registered check without a result shows `<check>: NO RESULT` with the boot time.

## [3.0.0] - 2026-11-12

### Added

- Second check `apt-updates` (`/usr/local/sbin/apt-updates-check`): lists the package updates
  the package lists offer, by name and with security updates separately, says how old the
  lists are, and warns in orange about security updates, about lists older than two days and
  about an apt update that reached no repository. It simulates `apt-get dist-upgrade` without
  locking and without writing apt's cache files.
- `/etc/apt/apt.conf.d/80login-warnings`: refreshes the package lists once a day through
  `apt-daily.timer` (`APT::Periodic::Update-Package-Lists "1"`; Debian does not do this by
  default), records when an apt update starts and when it reaches a repository
  (`/var/lib/login-warnings`), and runs the checks after every apt update.
- Common runner `/usr/local/sbin/login-warnings`: runs every enabled check (after boot, dpkg
  and apt update), shows the results (`login-warnings show`), and switches checks on and off
  (`login-warnings list`, `enable <check>`, `disable <check>`). A switched-off check is kept as
  `/etc/login-warnings.d/<check>.off` and stays off on updates. `login-warnings --version`.

### Changed

- `pg-collation-check.service` and `/etc/dpkg/dpkg.cfg.d/pg-collation-check` are replaced by
  `login-warnings.service` and `/etc/dpkg/dpkg.cfg.d/login-warnings`, which run every enabled
  check; `install.sh` removes the old files.
- The login shows the results of enabled checks only (`/etc/profile.d/login-warnings.sh` runs
  `login-warnings show`), instead of every file in `/run/login-warnings`.
- `install.sh` no longer requires PostgreSQL: it registers `apt-updates` always and
  `pg-collation` only with a local PostgreSQL.
- `pg-collation-check` also accepts `--trigger apt` and rejects unknown triggers.

### Removed

- `pg-collation-fix --version`; the version is now shown by `login-warnings --version`.

## [2.1.0] - 2026-11-12

### Changed

- The login is never silent: without a mismatch `pg-collation-check` writes a green line
  `PostgreSQL collation versions OK - checked <date time zone> (<trigger>)` instead of removing
  its file, because an empty login looked exactly like a check that never ran.
- A failed check (a cluster cannot be queried) writes an orange FAILED line with date and time,
  followed by the last successful result, instead of silently keeping the old file. The last
  successful result is kept in `/run/login-warnings/.pg-collation.last`.

### Added

- `/etc/login-warnings.d/pg-collation` registers the check. When a registered check has no
  result file, the login shell reports `pg-collation: no result since boot (<boot time>).
  Run: pg-collation-check`.

## [2.0.1] - 2026-11-12

### Changed

- The repository is renamed from `pg-collation-check` to `login-warnings`, because further
  checks are to follow; `pg-collation-check` stays the name of the first check. The README
  installs to `/usr/local/src/login-warnings` and explains how to move a server installed
  from the old name. The installed files keep their names; only comments and the
  `Documentation=` link of the systemd unit change.

### Fixed

- README: the installation without git now removes the old folder before extracting, so files
  dropped from the repository do not stay behind (`90-pg-collation` remained after the update
  from 1.0.0).

## [2.0.0] - 2026-11-12

### Changed

- The warning no longer comes from the login message. `pg-collation-check` (formerly
  `/etc/update-motd.d/90-pg-collation`) writes it to `/run/login-warnings/pg-collation`, and
  `/etc/profile.d/login-warnings.sh` shows that file in every interactive login shell. It now
  appears in every terminal window, also further windows on the same SSH connection, for every
  user, and logins no longer query PostgreSQL.
- The warning states when the check ran (at boot, after a package change, by hand) and how
  to run it again.
- A database also counts as affected when its stored version differs from the glibc installed
  on disk (libc provider), so a glibc update is reported before PostgreSQL is restarted. The
  warning then asks for a reboot or a PostgreSQL restart first, because a reindex would still
  use the old glibc.
- If a cluster cannot be queried, the previous result is kept and the check exits with 1
  instead of reporting no mismatch.
- `pg-collation-fix` ends with a hint to reboot or run the check.
- The pre-commit hook checks every file except `*.cmd` for CRLF, not only scripts.

### Added

- `pg-collation-check.service`: runs the check once after every boot, after PostgreSQL.
- `/etc/dpkg/dpkg.cfg.d/pg-collation-check`: runs the check after every dpkg run.

### Removed

- `/etc/update-motd.d/90-pg-collation`; `install.sh` deletes it when updating from 1.x.

## [1.1.0] - 2026-11-12

### Changed

- The login banner is printed in orange (index 208 of the 256-colour palette), so it stands out
  as a warning among the other login messages. The colour is reset at its end.

## [1.0.0] - 2026-11-12

### Added

- Login banner `/etc/update-motd.d/90-pg-collation`: at every login it checks all online
  primary clusters running PostgreSQL 15 or newer and lists the databases whose stored
  collation version differs from the one the operating system provides, together with the
  fix instructions. It prints nothing while everything matches.
- `/usr/local/sbin/pg-collation-fix`: runs `REINDEX DATABASE` and then
  `ALTER DATABASE ... REFRESH COLLATION VERSION` on every affected database. The version is
  only refreshed after a successful reindex; a failed database is reported, the others are
  still processed, and the script exits with status 1. `--version` prints the version.
- `install.sh` copies both scripts into place and prints the installed version, the
  clusters and the current status.
- Pre-commit hook (`_git_hooks/pre-commit`, installed with `install-git-hooks.cmd` or
  `install-git-hooks.ps1`): refuses scripts with CRLF line endings and commits without a new
  version.
