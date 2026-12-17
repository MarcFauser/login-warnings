#!/bin/bash
# install.sh
#
# Installs login-warnings on Debian-based systems:
#   /usr/local/sbin/login-warnings               runs the checks, shows the results, switches checks on and off
#   /usr/local/sbin/apt-updates-check            writes /run/login-warnings/apt-updates
#   /usr/local/sbin/ssh-password-check           writes /run/login-warnings/ssh-password
#   /usr/local/sbin/pg-collation-check           writes /run/login-warnings/pg-collation
#   /usr/local/sbin/pg-collation-fix             rebuilds indexes, refreshes the collation version
#   /usr/local/sbin/restart-check                writes /run/login-warnings/restart
#   /usr/local/sbin/zvol-links-check             writes /run/login-warnings/zvol-links; --repair at boot
#   /usr/local/sbin/nvm-node-check               writes /run/login-warnings/nvm-node
#   /usr/local/sbin/failed-units-check           prints the failed-units section each time the display is shown
#   /usr/local/sbin/firmware-updates-check       writes /run/login-warnings/firmware-updates
#   /usr/local/sbin/docker-updates-check         writes /run/login-warnings/docker-updates
#   /etc/systemd/system/login-warnings.service   runs the checks after every boot
#   /etc/systemd/system/login-warnings-zvol-repair.service
#                                                repairs missing zvol links at boot (where ZFS is installed)
#   /etc/dpkg/dpkg.cfg.d/login-warnings          runs the checks after every dpkg run
#   /etc/apt/apt.conf.d/80login-warnings         refreshes the package lists daily, runs the checks after every apt update
#   /etc/profile.d/login-warnings.sh             shows the results in every interactive login shell
#   /etc/login-warnings.d/<check>                one file per enabled check (<check>.off: switched off)
#   /var/lib/login-warnings                      when the last apt update started and reached a repository, whether one is unfinished
#   /var/cache/login-warnings                    Node.js's release list and schedule (nvm-node), the
#                                                registries' last answers (docker-updates); created
#                                                by the checks
#
# Registers apt-updates and restart, failed-units where systemd is the init system,
# ssh-password if an SSH server (sshd) is installed, pg-collation if PostgreSQL is installed
# locally (Debian/PGDG packages, or the PostgreSQL bundled with the GitLab Linux package) or
# runs in a Docker container, zvol-links where ZFS has volumes, nvm-node where nvm has
# installed a Node.js, firmware-updates where fwupd is installed, and docker-updates where
# Docker is installed. A check that was
# switched off (login-warnings disable) stays off. Run as root from the unpacked release
# archive (/usr/local/src/login-warnings) or a checkout of this repository. Safe to run again;
# existing files are overwritten, which is also how updates are applied (login-warnings update
# runs it). Removes what versions 1.x and 2.x installed under other names.
set -euo pipefail

src=$(dirname "$(readlink -f "$0")")

if [ "$(id -u)" -ne 0 ]
then
    echo "Please run as root." >&2
    exit 1
fi

for file in login-warnings apt-updates-check ssh-password-check pg-collation-check pg-collation-fix \
    restart-check zvol-links-check nvm-node-check failed-units-check firmware-updates-check docker-updates-check login-warnings.service login-warnings-zvol-repair.service dpkg-login-warnings.cfg apt-login-warnings.conf login-warnings.sh
do
    if [ ! -f "$src/$file" ]
    then
        echo "$src/$file not found. Run install.sh from a complete checkout of the repository." >&2
        exit 1
    fi
done

for dir in /etc/systemd/system /etc/dpkg/dpkg.cfg.d /etc/apt/apt.conf.d /etc/profile.d
do
    if [ ! -d "$dir" ]
    then
        echo "$dir not found; this needs systemd, dpkg, apt and /etc/profile.d." >&2
        exit 1
    fi
done

if ! command -v apt-get >/dev/null 2>&1
then
    echo "apt-get not found; this needs Debian or a derivative." >&2
    exit 1
fi

# Up to 3.4.0 an unfinished apt update was told by comparing the start and success stamps;
# since 3.4.1 apt-updates-check leaves a marker at the start and removes it on success. An
# unfinished apt update recorded by an older version (its apt-updates-check does not know the
# marker) is carried over, read the way that version read it. Runs before the new
# apt-updates-check replaces the old one.
state=/var/lib/login-warnings
if [ -f "$state/apt-update-start" ] && [ ! -e "$state/apt-update-pending" ] &&
    [ -f /usr/local/sbin/apt-updates-check ] &&
    ! grep -q 'apt-update-pending' /usr/local/sbin/apt-updates-check
then
    start=$(cat "$state/apt-update-start")
    success=$(cat "$state/apt-update-success" 2>/dev/null || true)
    case $start in '' | *[!0-9]*) start="" ;; esac
    case $success in '' | *[!0-9]*) success="" ;; esac
    if [ -n "$start" ] && { [ -z "$success" ] || [ "$success" -lt "$start" ]; }
    then
        printf '%s\n' "$start" > "$state/apt-update-pending.tmp"
        chmod 0644 "$state/apt-update-pending.tmp"
        mv -f "$state/apt-update-pending.tmp" "$state/apt-update-pending"
        echo "Carried over: the apt update started $(date -d "@$start" '+%Y-%m-%d %H:%M:%S %:z') reached no repository or did not finish."
    fi
fi

install -m 0755 -o root -g root "$src/login-warnings" /usr/local/sbin/login-warnings
install -m 0755 -o root -g root "$src/apt-updates-check" /usr/local/sbin/apt-updates-check
install -m 0755 -o root -g root "$src/ssh-password-check" /usr/local/sbin/ssh-password-check
install -m 0755 -o root -g root "$src/pg-collation-check" /usr/local/sbin/pg-collation-check
install -m 0755 -o root -g root "$src/pg-collation-fix" /usr/local/sbin/pg-collation-fix
install -m 0755 -o root -g root "$src/restart-check" /usr/local/sbin/restart-check
install -m 0755 -o root -g root "$src/zvol-links-check" /usr/local/sbin/zvol-links-check
install -m 0755 -o root -g root "$src/nvm-node-check" /usr/local/sbin/nvm-node-check
install -m 0755 -o root -g root "$src/failed-units-check" /usr/local/sbin/failed-units-check
install -m 0755 -o root -g root "$src/firmware-updates-check" /usr/local/sbin/firmware-updates-check
install -m 0755 -o root -g root "$src/docker-updates-check" /usr/local/sbin/docker-updates-check
install -m 0644 -o root -g root "$src/login-warnings.service" /etc/systemd/system/login-warnings.service
install -m 0644 -o root -g root "$src/login-warnings-zvol-repair.service" /etc/systemd/system/login-warnings-zvol-repair.service
install -m 0644 -o root -g root "$src/dpkg-login-warnings.cfg" /etc/dpkg/dpkg.cfg.d/login-warnings
install -m 0644 -o root -g root "$src/apt-login-warnings.conf" /etc/apt/apt.conf.d/80login-warnings
install -m 0644 -o root -g root "$src/login-warnings.sh" /etc/profile.d/login-warnings.sh
install -d -m 0755 -o root -g root /etc/login-warnings.d /var/lib/login-warnings

removed=()
# 2.x ran pg-collation-check from its own unit and dpkg hook; login-warnings runs it now.
if [ -e /etc/systemd/system/pg-collation-check.service ]
then
    systemctl disable --quiet pg-collation-check.service 2>/dev/null || true
    rm -f /etc/systemd/system/pg-collation-check.service \
          /etc/systemd/system/multi-user.target.wants/pg-collation-check.service
    removed+=(/etc/systemd/system/pg-collation-check.service)
fi
if [ -e /etc/dpkg/dpkg.cfg.d/pg-collation-check ]
then
    rm -f /etc/dpkg/dpkg.cfg.d/pg-collation-check
    removed+=(/etc/dpkg/dpkg.cfg.d/pg-collation-check)
fi
# 1.x showed the warning as a login message.
if [ -e /etc/update-motd.d/90-pg-collation ]
then
    rm -f /etc/update-motd.d/90-pg-collation
    removed+=(/etc/update-motd.d/90-pg-collation)
fi

# Registers a check as on, unless it was switched off.
register()
{
    if [ -f "/etc/login-warnings.d/$1.off" ]
    then
        echo "  $1: switched off, stays off (login-warnings enable $1)"
        return
    fi
    printf '%s-check\n' "$1" > "/etc/login-warnings.d/$1.tmp"
    chmod 0644 "/etc/login-warnings.d/$1.tmp"
    mv -f "/etc/login-warnings.d/$1.tmp" "/etc/login-warnings.d/$1"
    echo "  $1: on"
}

echo "Registering checks:"
register apt-updates
register restart
# What sd_booted() tests: the directory exists while systemd is the init system.
if [ -d /run/systemd/system ]
then
    register failed-units
else
    echo "  failed-units: not registered, systemd is not the init system (no /run/systemd/system)"
fi
if command -v sshd >/dev/null 2>&1
then
    register ssh-password
else
    echo "  ssh-password: not registered, no SSH server (sshd, package openssh-server)"
fi
postgresql=0
gitlab=0
if id postgres >/dev/null 2>&1 && command -v psql >/dev/null 2>&1
then
    postgresql=1
fi
# GitLab Linux package with its bundled PostgreSQL enabled (runit supervises it).
if [ -x /opt/gitlab/bin/gitlab-psql ] && [ -e /opt/gitlab/service/postgresql ]
then
    gitlab=1
fi
# PostgreSQL in Docker containers, found by its server process; the check lists them.
containers=""
if command -v docker >/dev/null 2>&1
then
    containers=$(/usr/local/sbin/pg-collation-check --containers 2>/dev/null || true)
fi
if [ "$postgresql" -eq 1 ] || [ "$gitlab" -eq 1 ] || [ -n "$containers" ]
then
    register pg-collation
else
    echo "  pg-collation: not registered, no local PostgreSQL (no user postgres with psql,"
    echo "    no PostgreSQL of the GitLab Linux package, none running in a Docker container)"
fi
zfs=0
zvol_names=""
if command -v zfs >/dev/null 2>&1
then
    zfs=1
    # Caught whole, not piped into head: under pipefail, head could end the pipe with SIGPIPE.
    zvol_names=$(zfs list -H -t volume -o name 2>/dev/null || true)
fi
if [ -n "$zvol_names" ]
then
    register zvol-links
else
    echo "  zvol-links: not registered, no ZFS volumes (zfs list -t volume)"
fi
# The nvm directories with a Node.js (<home>/.nvm of every account, those of running nodes).
nvm_dirs=$(/usr/local/sbin/nvm-node-check --dirs 2>/dev/null || true)
if [ -n "$nvm_dirs" ]
then
    register nvm-node
else
    echo "  nvm-node: not registered, no Node.js installed with nvm (<home>/.nvm/versions/node)"
fi
if command -v fwupdmgr >/dev/null 2>&1
then
    register firmware-updates
else
    echo "  firmware-updates: not registered, fwupd is not installed (fwupdmgr)"
fi
if command -v docker >/dev/null 2>&1
then
    register docker-updates
else
    echo "  docker-updates: not registered, Docker is not installed (docker)"
fi

systemctl daemon-reload
systemctl enable --quiet login-warnings.service
# The repair runs only where the check is switched on (its unit has a condition on the check's
# file), so it is enabled wherever ZFS is installed: switching the check on later needs nothing
# else.
if [ "$zfs" -eq 1 ]
then
    systemctl enable --quiet login-warnings-zvol-repair.service
fi

echo
echo "Installed $(/usr/local/sbin/login-warnings --version):"
echo "  /usr/local/sbin/login-warnings"
echo "  /usr/local/sbin/apt-updates-check"
echo "  /usr/local/sbin/ssh-password-check"
echo "  /usr/local/sbin/pg-collation-check"
echo "  /usr/local/sbin/pg-collation-fix"
echo "  /usr/local/sbin/restart-check"
echo "  /usr/local/sbin/zvol-links-check"
echo "  /usr/local/sbin/nvm-node-check"
echo "  /usr/local/sbin/failed-units-check"
echo "  /usr/local/sbin/firmware-updates-check"
echo "  /usr/local/sbin/docker-updates-check"
echo "  /etc/systemd/system/login-warnings.service (enabled)"
if [ "$zfs" -eq 1 ]
then
    echo "  /etc/systemd/system/login-warnings-zvol-repair.service (enabled)"
else
    echo "  /etc/systemd/system/login-warnings-zvol-repair.service (not enabled, no ZFS)"
fi
echo "  /etc/dpkg/dpkg.cfg.d/login-warnings"
echo "  /etc/apt/apt.conf.d/80login-warnings"
echo "  /etc/profile.d/login-warnings.sh"
for file in ${removed[@]+"${removed[@]}"}
do
    echo "Removed $file (older version)"
done
echo
/usr/local/sbin/login-warnings list
echo

if [ "$postgresql" -eq 1 ] && command -v pg_lsclusters >/dev/null 2>&1
then
    echo "Clusters (only PostgreSQL 15+ can be checked):"
    pg_lsclusters
    echo
fi
if [ "$gitlab" -eq 1 ]
then
    echo "GitLab's bundled PostgreSQL:"
    /opt/gitlab/bin/gitlab-ctl status postgresql || true
    echo
fi
if [ -n "$containers" ]
then
    echo "PostgreSQL in Docker containers (only 15+ can be checked):"
    printf '%s\n' "$containers" | sed 's/^/  /'
    echo
fi
if [ -n "$nvm_dirs" ]
then
    echo "nvm directories with a Node.js:"
    printf '%s\n' "$nvm_dirs" | sed 's/^/  /'
    echo
fi

# Runs every enabled check by hand and shows the results.
/usr/local/sbin/login-warnings
