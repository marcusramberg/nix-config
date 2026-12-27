# Distribution module for tb323fu-linux's tools/install/install.sh: puts this
# flake's mlegion system on the tablet instead of upstream's NixOS.
#
#   DISTRO=/path/to/install-module.sh tools/install/install.sh
#
# Nothing is evaluated or built here. The system is built where the flake is
# and copied into the store of the PC that runs the installer; this module
# copies it on into the image through that PC's nix daemon. The installer runs
# in an Ubuntu container, which therefore needs -v /nix:/nix:ro.
#
#   MLEGION_SYSTEM=   the system to install. Default: where the link
#                     mlegion-system next to this file points.
DISTRO_TITLE="NixOS (mlegion)"
DISTRO_STATUS=custom
DISTRO_MINUTES="15-30 min"
# the user of nixos/; the installer sets its password
DISTRO_USER=marcus
MLEGION_SYSTEM=${MLEGION_SYSTEM:-$(readlink -f "$(dirname "${BASH_SOURCE[0]}")/mlegion-system")}

distro_about() {
	cat <<EOF2
Copies the prebuilt system $MLEGION_SYSTEM
from this PC's store into the image, activates it once, and adds the tablet's firmware as
/lib/firmware. Needs no network.
EOF2
}

# The store paths, the system profile and a first activation (users, /etc), so
# the initramfs finds a complete system and the installer can set a password.
mlegion_system() { # MNT
	local sys=$MLEGION_SYSTEM r=/run/mlegion-root rc
	local fwpath=/sys/module/firmware_class/parameters/path modprobe=/proc/sys/kernel/modprobe old_fw old_mp
	[ -x "$sys/sw/bin/nixos-install" ] || { warn "no system at '$sys': is /nix mounted in the container, and mlegion-system next to the module?"; return 1; }
	[ -S /nix/var/nix/daemon-socket/socket ] || { warn "no nix daemon socket under /nix: the store cannot be read"; return 1; }
	# nixos-install wants every directory above the root to be mode 755
	# private: mounts made under it must not appear under $1 as well
	$SUDO mkdir -p $r && $SUDO mount --bind "$1" $r && $SUDO mount --make-private $r || return 1
	# The activation writes its firmware and modprobe paths to the running
	# kernel, which is this PC's: they are put back below.
	old_fw=$(cat $fwpath 2>/dev/null); old_mp=$(cat $modprobe 2>/dev/null)
	(
		PATH=$sys/sw/bin:$PATH
		$SUDO env PATH="$PATH" nixos-install --root $r --system "$sys" --no-bootloader --no-root-passwd --no-channel-copy &&
			$SUDO env PATH="$PATH" nixos-enter --root $r -c true
	)
	rc=$?
	[ -z "$old_fw" ] || printf '%s' "$old_fw" | $SUDO tee $fwpath >/dev/null
	[ -z "$old_mp" ] || printf '%s\n' "$old_mp" | $SUDO tee $modprobe >/dev/null
	# the activation wrote to the target's /run, a tmpfs once booted
	$SUDO find "$r/run" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null
	$SUDO umount -R $r || { warn "$r is still mounted: the image must not be packed while it is"; return 1; }
	return $rc
}

# What is this tablet's own and stays out of the store: its firmware (where
# the kernel looks, and where machines/mlegion's links point) and its settings.
mlegion_device_files() { # MNT
	local tplg=qcom/kaanapali/LENOVO-TB323FU-tplg.bin f
	[ -d "$FW/qcom" ] || { warn "no firmware in $FW (firmware step)"; return 1; }
	run $SUDO mkdir -p "$1/lib/firmware" "$1/etc/tb323fu" || return 1
	run $SUDO cp -a "$FW/." "$1/lib/firmware/" || return 1
	[ -e "$1/lib/firmware/$tplg" ] || run $SUDO install -Dm644 "$repo/firmware/audio/${tplg##*/}" "$1/lib/firmware/$tplg" || return 1
	# android-boot.sha256 arms the emergency key (volume up+down 10 s), the way back to Android
	for f in android-boot.sha256 bt-address audio.conf emergency-key.conf; do
		[ ! -e "$WORK/config/$f" ] || [ -e "$1/etc/tb323fu/$f" ] || run $SUDO cp "$WORK/config/$f" "$1/etc/tb323fu/$f" || return 1
	done
	# copies from a user's PC keep its uid
	run $SUDO chown -R 0:0 "$1/lib/firmware" "$1/etc/tb323fu"
}

distro_build() { # MNT USER
	if [ $DRY = 1 ]; then say "  [dry-run] copy $MLEGION_SYSTEM into $1, $FW into $1/lib/firmware"; return 0; fi
	mlegion_system "$1" && mlegion_device_files "$1"
}

# /etc is NixOS's own: the password goes through its passwd, and the root
# grows by x-systemd.growfs instead of the installer's service
distro_set_password() { $SUDO chroot "$1" /nix/var/nix/profiles/system/sw/bin/passwd "$2" </dev/tty; }
distro_chpasswd() { $SUDO chroot "$1" /nix/var/nix/profiles/system/sw/bin/chpasswd; }
distro_growroot() { :; }
