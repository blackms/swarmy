#!/bin/sh
# Installs the swarmy binary from a GitHub release on Linux and macOS:
#
#   curl -fsSL https://raw.githubusercontent.com/koorchik/swarmy/main/install.sh | sh
#
# It picks the archive for this machine, checks it against the release's SHA256SUMS and puts the
# binary in one directory:
#   SWARMY_VERSION       a version (0.2.9) instead of the latest release
#   SWARMY_INSTALL_DIR   where the binary goes (default: ~/.local/bin)
# Nothing else is touched: no sudo, no shell profile edits. Uninstall: rm "$SWARMY_INSTALL_DIR/swarmy".
set -eu

REPO=koorchik/swarmy
DIR=${SWARMY_INSTALL_DIR:-$HOME/.local/bin}

say() { printf 'swarmy-install: %s\n' "$*" >&2; }
die() { say "$*"; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "needs $1"; }

need curl
need tar
need uname

case "$(uname -s)" in
Linux)
    case "$(uname -m)" in
    x86_64 | amd64) target=x86_64-unknown-linux-musl ;;
    aarch64 | arm64) target=aarch64-unknown-linux-musl ;;
    armv7l | armv8l) target=armv7-unknown-linux-musleabihf ;;
    armv6l) target=arm-unknown-linux-musleabihf ;;
    *) die "no build for $(uname -m) yet; see https://github.com/$REPO#building-from-source" ;;
    esac
    ;;
Darwin) target=universal-apple-darwin ;;
*) die "$(uname -s): use the Windows .zip or another option from https://github.com/$REPO#quick-start" ;;
esac

if [ -n "${SWARMY_VERSION:-}" ]; then
    version=${SWARMY_VERSION#v}
else
    # The redirect of /releases/latest names the tag; no API call, no rate limit.
    latest=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest") ||
        die "could not reach github.com"
    version=${latest##*/v}
    case "$version" in
    [0-9]*) ;;
    *) die "could not tell the latest version from $latest" ;;
    esac
fi

name="swarmy-$version-$target"
base="https://github.com/$REPO/releases/download/v$version"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

say "downloading swarmy $version for $target"
curl -fsSL -o "$tmp/$name.tar.gz" "$base/$name.tar.gz" || die "no archive $name.tar.gz in release v$version"
curl -fsSL -o "$tmp/SHA256SUMS" "$base/SHA256SUMS" || die "no SHA256SUMS in release v$version"

expected=$(awk -v f="$name.tar.gz" '$2 == f || $2 == "*" f { print $1 }' "$tmp/SHA256SUMS")
[ -n "$expected" ] || die "$name.tar.gz is not in SHA256SUMS"
if command -v sha256sum >/dev/null 2>&1; then
    actual=$(sha256sum "$tmp/$name.tar.gz" | awk '{ print $1 }')
elif command -v shasum >/dev/null 2>&1; then
    actual=$(shasum -a 256 "$tmp/$name.tar.gz" | awk '{ print $1 }')
else
    die "needs sha256sum or shasum to check the download"
fi
[ "$actual" = "$expected" ] || die "checksum mismatch for $name.tar.gz"

tar -xzf "$tmp/$name.tar.gz" -C "$tmp"
mkdir -p "$DIR"
# Into a temporary name first, then renamed: a running swarmy keeps its old file.
cp "$tmp/$name/swarmy" "$DIR/.swarmy.new"
chmod 755 "$DIR/.swarmy.new"
mv -f "$DIR/.swarmy.new" "$DIR/swarmy"
say "installed $DIR/swarmy ($("$DIR/swarmy" --version))"

case ":$PATH:" in
*":$DIR:"*) ;;
*) say "$DIR is not on your PATH: add it in your shell profile, e.g. export PATH=\"$DIR:\$PATH\"" ;;
esac
say "man page and shell completions: 'swarmy man', 'swarmy completions <shell>'"
say "try it: swarmy demo"
