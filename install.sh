#!/bin/sh
# Rin Agent installer for Linux and macOS.
#
#   curl -fsSL https://raw.githubusercontent.com/kyrin-labs/rin/main/install.sh | sh
#
# Installs the Blood toolchain (if needed), downloads the Rin source, builds the
# single-binary `rin` with Blood, and installs it to $RIN_PREFIX/bin (default
# ~/.local/bin).
#
# Env:
#   RIN_VERSION    git ref to install (default: main; tags like v0.6.0 work)
#   RIN_PREFIX     install prefix (default: $HOME/.local)
#   RIN_BIN_DIR    binary directory (default: $RIN_PREFIX/bin)
#   RIN_DATA_DIR   source checkout (default: $RIN_PREFIX/share/rin)
#   BLOOD_HOME     Blood toolchain root (default: ~/.blood)
#   BLOOD_CC       clang executable for Blood (default: clang from PATH)
set -eu

say() { printf '%s\n' "$*"; }
err() { printf 'rin-install: %s\n' "$*" >&2; }
die() { err "$*"; exit 1; }

REPO="${RIN_REPO:-kyrin-labs/rin}"
REF="${RIN_VERSION:-main}"
PREFIX="${RIN_PREFIX:-$HOME/.local}"
BIN_DIR="${RIN_BIN_DIR:-$PREFIX/bin}"
DATA_DIR="${RIN_DATA_DIR:-$PREFIX/share/rin}"
BLOOD_HOME_DIR="${BLOOD_HOME:-$HOME/.blood}"
BLOOD_VERSION="${BLOOD_VERSION:-0.0.22}"
BLOOD_INSTALL_URL="https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh"

need() {
  command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

need uname
need curl
need tar
need mktemp

OS=$(uname -s)
case "$OS" in
  Linux|Darwin) ;;
  *) die "unsupported OS: $OS (Linux and macOS only)" ;;
esac
ARCH=$(uname -m)
say "rin-install: $OS $ARCH, ref $REF"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/rin-install.XXXXXX")
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT HUP INT TERM

# ---- 1. Blood toolchain -----------------------------------------------------
BLOOD_BIN=""
if [ -n "${BLOOD_BIN_PATH:-}" ] && [ -x "$BLOOD_BIN_PATH" ]; then
  BLOOD_BIN="$BLOOD_BIN_PATH"
elif command -v blood >/dev/null 2>&1; then
  BLOOD_BIN=$(command -v blood)
elif [ -x "$BLOOD_HOME_DIR/bin/blood" ]; then
  BLOOD_BIN="$BLOOD_HOME_DIR/bin/blood"
elif [ -x "$HOME/.local/bin/blood" ]; then
  BLOOD_BIN="$HOME/.local/bin/blood"
fi

if [ -z "$BLOOD_BIN" ]; then
  say "rin-install: installing the Blood toolchain ($BLOOD_VERSION) into $BLOOD_HOME_DIR ..."
  curl -fsSL "$BLOOD_INSTALL_URL" -o "$TMP/blood-install.sh" || die "could not download the Blood installer"
  if [ "$BLOOD_HOME_DIR" = "$HOME/.blood" ]; then
    sh "$TMP/blood-install.sh" --version "$BLOOD_VERSION" || die "Blood toolchain install failed"
  else
    sh "$TMP/blood-install.sh" --version "$BLOOD_VERSION" --root "$BLOOD_HOME_DIR" || die "Blood toolchain install failed"
  fi
  if [ -x "$BLOOD_HOME_DIR/bin/blood" ]; then
    BLOOD_BIN="$BLOOD_HOME_DIR/bin/blood"
  elif [ -x "$HOME/.local/bin/blood" ]; then
    BLOOD_BIN="$HOME/.local/bin/blood"
  else
    die "Blood toolchain installed, but the blood binary was not found under $BLOOD_HOME_DIR"
  fi
fi
say "rin-install: blood = $BLOOD_BIN ($("$BLOOD_BIN" --version 2>/dev/null || echo '?'))"

# ---- 2. clang (Blood's C backend) ------------------------------------------
if [ -z "${BLOOD_CC:-}" ]; then
  if command -v clang >/dev/null 2>&1; then
    BLOOD_CC=$(command -v clang)
  elif [ -x /usr/bin/clang ]; then
    BLOOD_CC=/usr/bin/clang
  elif [ "$OS" = Darwin ] && [ -x /usr/bin/xcrun ]; then
    C=$(xcrun --find clang 2>/dev/null || true)
    [ -n "$C" ] && BLOOD_CC="$C"
  fi
fi
if [ -z "${BLOOD_CC:-}" ] || [ ! -x "${BLOOD_CC%% *}" ]; then
  if [ "$OS" = Darwin ]; then
    err "clang was not found. Install Apple's command line tools first:"
    err "  xcode-select --install"
  else
    err "clang was not found. Install it with your package manager, for example:"
    err "  Debian/Ubuntu: sudo apt-get install -y clang"
    err "  Fedora:        sudo dnf install -y clang"
    err "  Arch:          sudo pacman -S --needed clang"
  fi
  die "clang is required to build rin"
fi
say "rin-install: clang = $BLOOD_CC"
export BLOOD_CC

# ---- 3. Rin source ----------------------------------------------------------
case "$REF" in
  */*) die "RIN_VERSION must be a branch or tag name without '/'" ;;
esac
URL="https://github.com/$REPO/archive/refs/heads/$REF.tar.gz"
if ! curl -fsSL "$URL" -o "$TMP/rin.tar.gz" 2>/dev/null; then
  URL="https://github.com/$REPO/archive/refs/tags/$REF.tar.gz"
  curl -fsSL "$URL" -o "$TMP/rin.tar.gz" || die "could not download $REPO @ $REF"
fi
say "rin-install: downloaded $URL"

mkdir -p "$TMP/src"
tar -xzf "$TMP/rin.tar.gz" -C "$TMP/src" --strip-components 1 || die "could not extract source"
[ -f "$TMP/src/package.blood" ] || die "downloaded archive does not look like the Rin source"

# ---- 4. Fetch deps + build --------------------------------------------------
say "rin-install: fetching Blood packages (tui/terminal/std deps) ..."
if ! (cd "$TMP/src" && PATH="$BLOOD_HOME_DIR/bin:$HOME/.local/bin:$PATH" "$BLOOD_BIN" pkg fetch >"$TMP/fetch.log" 2>&1); then
  echo "--- fetch log (tail) ---" >&2
  tail -n 30 "$TMP/fetch.log" >&2 || true
  die "blood pkg fetch failed"
fi
say "rin-install: building rin with Blood ..."
if ! (cd "$TMP/src" && PATH="$BLOOD_HOME_DIR/bin:$HOME/.local/bin:$PATH" "$BLOOD_BIN" build -o rin >"$TMP/build.log" 2>&1); then
  echo "--- build log (tail) ---" >&2
  tail -n 40 "$TMP/build.log" >&2 || true
  die "blood build failed"
fi
[ -x "$TMP/src/rin" ] || die "build finished but no rin binary was produced"

# ---- 5. Install -------------------------------------------------------------
mkdir -p "$BIN_DIR" "$DATA_DIR"
rm -rf "$DATA_DIR.new"
mkdir -p "$DATA_DIR.new"
cp -R "$TMP/src/." "$DATA_DIR.new/"
rm -rf "$DATA_DIR"
mv "$DATA_DIR.new" "$DATA_DIR"
if command -v install >/dev/null 2>&1; then
  install -m 755 "$TMP/src/rin" "$BIN_DIR/rin"
else
  cp "$TMP/src/rin" "$BIN_DIR/rin"
  chmod 755 "$BIN_DIR/rin"
fi

VER=$("$BIN_DIR/rin" --version 2>/dev/null || echo rin)
say "rin-install: installed $VER -> $BIN_DIR/rin"
say "rin-install: source kept at $DATA_DIR"

case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *)
    say ""
    say "Add rin to your PATH:"
    say "  export PATH=\"$BIN_DIR:\$PATH\""
    ;;
esac
say ""
say "Next:"
if [ -z "${OPENCODE_GO_API_KEY:-}" ] && [ ! -f "$HOME/.atlasr/opencode_go.key" ]; then
  say "  export OPENCODE_GO_API_KEY=...      # key from https://opencode.ai/console/go"
fi
say "  cd /path/to/your/repo"
say "  rin                                  # TUI (try /help, /skills, /model)"
say "Optional: add a project skill at .agents/skills/<name>/SKILL.md"
