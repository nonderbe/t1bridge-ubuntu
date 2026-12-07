#!/bin/bash
# Install / remove the Touch Bar OSD on the running system without rebuilding
# the t1bridge .deb (the next .deb built from this repo carries the same files).
#   touchbar-osd.sh install | remove | status
# Run as your own user; it uses sudo for the two files under /usr.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
UUID=t1bridge-osd@t1bridge-ubuntu
EXT_SRC=$HERE/files/gnome-shell-extension/$UUID
EXT_DST=/usr/share/gnome-shell/extensions/$UUID
PROV=/usr/lib/t1bridge/t1bridge-gnome-provider
BACKUP=/var/backups/t1bridge-gnome-provider.pre-osd

# owned_by_package: the OSD files already come from the t1bridge .deb, so this
# script must not replace or delete them.
owned_by_package() { dpkg -S "$EXT_DST/extension.js" >/dev/null 2>&1; }

# enabled_list add|remove: edit org.gnome.shell enabled-extensions directly
# (needed while the shell has not discovered the extension yet).
enabled_list() {
	python3 - "$1" "$UUID" <<'PY'
import ast, subprocess, sys
op, uuid = sys.argv[1], sys.argv[2]
cur = subprocess.run(["gsettings", "get", "org.gnome.shell", "enabled-extensions"],
                     capture_output=True, text=True, check=True).stdout.strip()
lst = [] if cur.startswith("@as") else ast.literal_eval(cur)
new = [u for u in lst if u != uuid] + ([uuid] if op == "add" else [])
if new != lst:
    subprocess.run(["gsettings", "set", "org.gnome.shell", "enabled-extensions", str(new)], check=True)
PY
}

[ "$(id -u)" -ne 0 ] || { echo "run as your normal user, not root" >&2; exit 1; }

case "${1:-}" in
install)
	if owned_by_package; then
		echo "The installed t1bridge package already contains the OSD; only enabling it."
	else
		bash -n "$HERE/files/t1bridge-gnome-provider"
		[ -e "$BACKUP" ] || sudo cp -p "$PROV" "$BACKUP"
		sudo install -m755 "$HERE/files/t1bridge-gnome-provider" "$PROV"
		sudo install -d -m755 "$EXT_DST"
		sudo install -m644 "$EXT_SRC/metadata.json" "$EXT_SRC/extension.js" "$EXT_DST/"
	fi
	# The provider runs fresh for every call: no renderer restart needed.
	if gnome-extensions enable "$UUID" 2>/dev/null; then
		echo "Extension enabled."
	else
		# A newly installed extension is only discovered after the next login
		# (Wayland cannot restart the shell); queue it in the enabled list.
		enabled_list add
		echo "Extension queued; log out and back in once to load it."
	fi
	;;
remove)
	gnome-extensions disable "$UUID" 2>/dev/null || :
	enabled_list remove
	if owned_by_package; then
		echo "Disabled. The OSD files belong to the t1bridge package and stay installed."
		sudo rm -f "$BACKUP"
	else
		sudo rm -rf "$EXT_DST"
		if [ -e "$BACKUP" ]; then sudo mv "$BACKUP" "$PROV"; fi
		echo "Removed."
	fi
	;;
status)
	gnome-extensions info "$UUID" 2>/dev/null || echo "extension: not loaded"
	cmp -s "$HERE/files/t1bridge-gnome-provider" "$PROV" && echo "provider: OSD version" || echo "provider: other version"
	"$PROV" v1 status
	;;
*)
	echo "usage: $0 install | remove | status" >&2; exit 2 ;;
esac
