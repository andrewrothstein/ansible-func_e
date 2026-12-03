#!/usr/bin/env sh
set -e
MIRROR=https://github.com/tetratelabs/func-e/releases/download
APP=func-e
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT INT TERM

fail() {
    echo "dl-checksums.sh: $*" >&2
    exit 1
}

# https://github.com/tetratelabs/func-e/releases/download/v0.7.0/func-e_0.7.0_linux_amd64.tar.gz

# dl <ver> <checksums file> <required|optional> <os> <arch> [archive type]
# an optional platform that upstream did not publish for <ver> is skipped
# (with a note on stderr); a required one aborts the script.
dl() {
    local ver="$1"
    local lchecksums="$2"
    local need="$3"
    local os="$4"
    local arch="$5"
    local archive_type="${6:-tar.gz}"
    local platform="${os}_${arch}"
    local file="${APP}_${ver}_${platform}.${archive_type}"
    local url="$MIRROR/v$ver/$file"
    local sum
    # checksum file lists names as "dist/<file>"; match the exact basename
    sum=$(awk -v f="$file" '{ n = $2; sub(/^\*/, "", n); sub(/^.*\//, "", n); if (n == f) print $1 }' "$lchecksums")
    if [ -z "$sum" ] && [ "$need" = optional ]; then
        echo "dl-checksums.sh: $file not published for $ver, skipping" >&2
        return 0
    fi
    if ! printf '%s\n' "$sum" | grep -Eq '^[0-9a-f]{64}$'; then
        fail "no valid sha256 for $file in ${APP}_${ver}_checksums.txt (got '$sum')"
    fi
    printf "    # %s\n" "$url"
    printf "    %s: sha256:%s\n" "$platform" "$sum"
}

dl_ver() {
    local ver="$1"
    # https://github.com/tetratelabs/func-e/releases/download/v0.7.0/func-e_0.7.0_checksums.txt
    local url="$MIRROR/v$ver/${APP}_${ver}_checksums.txt"
    local lchecksums="$DIR/${APP}_${ver}_checksums.txt"
    curl -fsSL --proto '=https' --tlsv1.2 -o "$lchecksums" "$url" \
        || fail "unable to download $url"

    printf "  # %s\n" "$url"
    printf "  '%s':\n" "$ver"

    dl "$ver" "$lchecksums" required darwin amd64
    dl "$ver" "$lchecksums" required darwin arm64
    dl "$ver" "$lchecksums" required linux arm64
    dl "$ver" "$lchecksums" required linux amd64
    # upstream stopped publishing windows builds after 1.1.4
    dl "$ver" "$lchecksums" optional windows amd64 zip
}

for v in "${@:-1.6.0}"; do
    dl_ver "$v"
done
