#!/usr/bin/env sh
set -eu
cd -- "$(dirname -- "$0")"
if [ -z "${GODOT:-}" ]; then
    if command -v godot4 >/dev/null 2>&1; then GODOT=godot4
    elif command -v godot >/dev/null 2>&1; then GODOT=godot
    else printf '%s\n' 'No encontré Godot. Instala Godot 4.7 o configura GODOT.' >&2; exit 127
    fi
fi
version=$("$GODOT" --version)
major=${version%%.*}
rest=${version#*.}
minor=${rest%%.*}
case "$major:$minor" in *[!0-9:]*|:*|*:) echo "Versión de Godot no reconocida: $version" >&2; exit 1;; esac
if [ "$major" != 4 ] || [ "$minor" -lt 7 ]; then
    echo "Bahía Omega necesita Godot 4.7 o posterior de la serie 4 (encontrado: $version)." >&2
    exit 1
fi
if [ -n "${BAHIA_GAMEDATA:-}" ]; then
    BAHIA_GAMEDATA=$(cd -- "$BAHIA_GAMEDATA" && pwd -P) || {
        echo 'BAHIA_GAMEDATA debe apuntar a una carpeta existente.' >&2; exit 1;
    }
    export BAHIA_GAMEDATA
    test -r "$BAHIA_GAMEDATA/sa/world_meta.json" && test -d "$BAHIA_GAMEDATA/sa/world_chunks" || {
        echo 'Faltan sa/world_meta.json o sa/world_chunks. Quita BAHIA_GAMEDATA para jugar Costa Violeta.' >&2; exit 1;
    }
fi
# Import only on a fresh copy; subsequent boots start directly.
if [ ! -s .godot/global_script_class_cache.cfg ]; then "$GODOT" --headless --path . --import; fi
if [ "${1:-}" = --check-crossing ]; then
    shift
    temp=$(mktemp -d)
    trap 'rm -rf -- "$temp"' EXIT HUP INT TERM
    export XDG_DATA_HOME="$temp"
    "$GODOT" --headless --path . --script tools/city_crossing_test.gd -- --fresh "$@"
    exit $?
fi
if [ "${1:-}" = --check ]; then shift; exec "$GODOT" --headless --path . -- --selftest "$@"; fi
exec "$GODOT" --path . -- "$@"
