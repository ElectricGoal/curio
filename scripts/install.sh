#!/bin/bash
# Installs Curio into /Applications without Finder's drag-and-drop, which
# macOS 27 refuses for apps not signed with an Apple Developer ID.
#
#   bash install.sh                       # the latest release from GitHub
#   bash install.sh Curio-0.0.5-arm64.dmg # a disk image you already have
#   curl -fsSL https://raw.githubusercontent.com/ElectricGoal/curio/main/scripts/install.sh | bash
#
# Replaces an existing /Applications/Curio.app; your settings, downloaded
# models and folder indexes are kept. CURIO_APPLICATIONS installs elsewhere.
set -euo pipefail

REPO="ElectricGoal/curio"
DESTINATION="${CURIO_APPLICATIONS:-/Applications}"
APP="$DESTINATION/Curio.app"

# Set once the old app is moved aside, until the new one is in place.
old=""
work=""
mount=""

fail() { echo "install.sh: $*" >&2; exit 1; }

cleanup() {
  # Failed or interrupted between the two renames: the previous version goes back.
  if [[ -n "$old" && ! -e "$APP" ]]; then mv "$old" "$APP" 2>/dev/null || true; fi
  rm -rf "$DESTINATION/.Curio.app.installing"
  if [[ -n "$mount" ]]; then hdiutil detach "$mount" -quiet 2>/dev/null || true; fi
  if [[ -n "$work" ]]; then rm -rf "$work"; fi
}

main() {
  [[ "$(uname -s)" == Darwin ]] || fail "Curio runs on macOS only."
  # Not `uname -m`: a Terminal running under Rosetta reports x86_64 on Apple Silicon.
  [[ "$(sysctl -in hw.optional.arm64)" == 1 ]] || fail "Curio needs an Apple Silicon Mac."
  [[ -w "$DESTINATION" ]] || fail "cannot write to $DESTINATION; run as an administrator, or set CURIO_APPLICATIONS."

  work="$(mktemp -d "${TMPDIR:-/tmp}/curio-install.XXXXXX")"
  mount="$work/volume"
  trap cleanup EXIT

  if [[ $# -ge 1 ]]; then
    [[ -f "$1" ]] || fail "no such disk image: $1"
    # A copy, because an image already open in Finder cannot be attached a second time.
    image="$work/${1##*/}"
    cp "$1" "$image"
  else
    echo "Finding the latest release of Curio…"
    status="$(curl -sSL -o "$work/release.json" -w '%{http_code}' \
      "https://api.github.com/repos/$REPO/releases/latest")" \
      || fail "could not reach GitHub; check your internet connection."
    [[ "$status" != 404 ]] || fail "no release of Curio has been published yet; see https://github.com/$REPO/releases"
    [[ "$status" == 200 ]] || fail "GitHub answered $status; try again later."
    url="$(grep -o '"browser_download_url": *"[^"]*/Curio-[^"]*-arm64\.dmg"' "$work/release.json" \
      | head -1 | sed 's/.*"\(https[^"]*\)"/\1/' || true)"
    [[ -n "$url" ]] || fail "the latest release has no Curio disk image; download one from https://github.com/$REPO/releases"
    image="$work/${url##*/}"
    echo "Downloading ${url##*/}…"
    curl -fL --progress-bar -o "$image" "$url" || fail "the download did not finish."
  fi

  # A private mount point: no Finder window, and no guessing the volume's name.
  mkdir "$mount"
  hdiutil attach "$image" -nobrowse -readonly -noautoopen -mountpoint "$mount" -quiet \
    || fail "could not open ${image##*/}; it may be damaged, so download it again."
  [[ -d "$mount/Curio.app" ]] || fail "${image##*/} does not contain Curio.app."

  if pgrep -x Curio >/dev/null; then
    echo "Quitting Curio…"
    osascript -e 'quit app "Curio"' >/dev/null 2>&1 || true
    for _ in {1..20}; do pgrep -x Curio >/dev/null || break; sleep 0.5; done
    if pgrep -x Curio >/dev/null; then fail "Curio is still running; quit it and try again."; fi
  fi

  echo "Installing to ${APP}…"
  # Copied beside the old app, then swapped in by renaming, so a failed copy or
  # an old app that cannot be deleted (owned by another user) leaves it intact.
  new="$DESTINATION/.Curio.app.installing"
  # Left by an interrupted install, or by an earlier one that could not remove the old app.
  rm -rf "$new"
  for leftover in "$DESTINATION"/.Curio.app.replaced-*; do rm -rf "$leftover" 2>/dev/null || true; done
  ditto "$mount/Curio.app" "$new"
  if [[ -e "$APP" ]]; then
    # Named before the move, so an interrupt at any point after it puts the old app back.
    old="$DESTINATION/.Curio.app.replaced-$$"
    mv "$APP" "$old" || fail "could not replace $APP; move it to the Trash, then run this again."
  fi
  if ! mv "$new" "$APP"; then
    [[ -n "$old" ]] || fail "could not put Curio in place at $APP."
    mv "$old" "$APP" || fail "could not put the new version in place, nor the previous one back; it is in $old."
    old=""
    fail "could not put the new version in place; the previous version is back in $APP."
  fi
  if [[ -n "$old" ]]; then
    local aside="$old"
    old=""
    rm -rf "$aside" 2>/dev/null \
      || echo "install.sh: the previous version, owned by another user, is left in $aside; remove it with: sudo rm -rf $(printf %q "$aside")" >&2
  fi
  # The "downloaded from the internet" mark is what makes macOS refuse to open it.
  xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

  version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist" 2>/dev/null || echo "?")"
  echo "Installed Curio $version."
  if [[ "${CURIO_NO_OPEN:-}" != 1 ]]; then open "$APP"; fi
}

# Run only once the whole script has arrived: a connection dropped part-way
# through `curl | bash` then runs nothing, and nothing can read the rest of it from stdin.
main "$@"
