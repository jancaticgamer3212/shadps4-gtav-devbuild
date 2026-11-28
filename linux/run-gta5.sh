#!/bin/sh
# Launch the GTA V dev build. Pass the .elf path, or let it read it from user/mounts.txt.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
cd "$here"

mounts="$here/user/mounts.txt"
elf="${1:-}"

if [ -z "$elf" ] && [ -f "$mounts" ]; then
    src=$(awk '!/^[ \t]*#/ && NF { sub(/[ \t]*->.*/, ""); print; exit }' "$mounts")
    [ -n "$src" ] && elf="${src%/}/gta5/build/dev_ng/game_orbis_release.elf"
fi

if [ -z "$elf" ]; then
    echo "usage: $0 /path/to/gta5/build/dev_ng/game_orbis_release.elf" >&2
    echo "   or: $0          (after running setup-mounts.sh)" >&2
    exit 1
fi

if [ ! -f "$elf" ]; then
    echo "error: ELF not found: $elf" >&2
    exit 1
fi

exec ./shadps4 --game "$elf"