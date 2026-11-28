#!/bin/sh
# Writes the mount that the GTA V dev build needs into user/mounts.txt.
# The guest path is always /host/x: — only the host-side root changes per machine.
set -eu

script_dir=$(cd "$(dirname "$0")" && pwd)
user_dir="$script_dir/user"
rel_elf="gta5/build/dev_ng/game_orbis_release.elf"

die() {
    echo "error: $*" >&2
    exit 1
}

root="${1:-}"
if [ -z "$root" ]; then
    for candidate in "$script_dir" "$PWD" /mnt/x "$HOME/gta5"; do
        if [ -f "$candidate/$rel_elf" ]; then
            root="$candidate"
            break
        fi
    done
fi

[ -n "$root" ] || die "no game folder found; usage: $0 /path/to/folder-containing-gta5"

root=$(cd "$root" 2>/dev/null && pwd) || die "not a directory: $root"
[ -f "$root/$rel_elf" ] || die "missing $root/$rel_elf"
[ -f "$root/gta5/build/dev_ng/ps4/audio/audio_rel.rpf" ] ||
    die "game data incomplete: $root/gta5/build/dev_ng/ps4/audio/audio_rel.rpf is missing"

mkdir -p "$user_dir"
if [ -f "$user_dir/mounts.txt" ]; then
    cp -a "$user_dir/mounts.txt" "$user_dir/mounts.txt.bak-$(date +%Y%m%d-%H%M%S)"
fi

cat > "$user_dir/mounts.txt" <<EOF
# shadPS4 extra mounts, written by setup-mounts.sh
# Format: <source> -> <destination>. The destination must stay /host/x:
$root/ -> /host/x:
EOF

echo "mount written: $user_dir/mounts.txt"
echo "  $root/ -> /host/x:"
echo "start the game with: $script_dir/run-gta5.sh"