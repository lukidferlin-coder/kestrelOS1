#!/usr/bin/env bash
# Verify every package named in the package lists exists for $SUITE.
# Only meaningful when apt on this machine points at the same suite with
# contrib/non-free/non-free-firmware enabled (the Docker builder does).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib.sh
. "$ROOT/scripts/lib.sh"
load_config

bad=0
while IFS= read -r p; do
  cand="$(apt-cache policy "$p" 2>/dev/null | awk '/Candidate:/{print $2}')"
  if [ -z "$cand" ] || [ "$cand" = "(none)" ]; then
    printf '  MISSING  %s\n' "$p"; bad=1
  fi
done < <(
  cat "$ROOT"/overlay/config/package-lists/*.list.chroot "$ROOT"/overlay/config/optional-lists/*.list.chroot |
  sed -e 's/#.*//' | tr -s ' \t' '\n' | grep -E '^[a-z0-9][a-z0-9+.-]+$' | sort -u
)
[ "$bad" -eq 0 ] && info "All packages resolvable on this host." || die "Some packages are not available for $SUITE here."
