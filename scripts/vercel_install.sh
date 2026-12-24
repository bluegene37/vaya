#!/usr/bin/env bash
# Gene - Dec, 8, 2026: install pinned Flutter SDK and web dependencies for Vercel builds
set -euo pipefail

export CI=true
export FLUTTER_SUPPRESS_ANALYTICS=true

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EFFECTIVE_SUPABASE_URL="${SUPABASE_URL:-${NEXT_PUBLIC_SUPABASE_URL:-}}"
EFFECTIVE_SUPABASE_KEY="${SUPABASE_ANON_KEY:-${SUPABASE_PUBLISHABLE_KEY:-${NEXT_PUBLIC_SUPABASE_ANON_KEY:-${NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY:-}}}}"

# Fail fast on Vercel if required Supabase vars are not set yet.
if [ -n "${VERCEL:-}" ] && [ "${ALLOW_UNCONFIGURED_SUPABASE:-0}" != "1" ]; then
  if [ -z "$EFFECTIVE_SUPABASE_URL" ] || [ -z "$EFFECTIVE_SUPABASE_KEY" ]; then
    echo "Error: Missing SUPABASE_URL or SUPABASE_ANON_KEY." >&2
    echo "Add SUPABASE_URL and SUPABASE_ANON_KEY in Vercel Project Settings -> Environment Variables." >&2
    exit 1
  fi
fi

# Gene - Dec, 24, 2026: reject insecure URLs or privileged keys before installing Flutter
if [ -n "$EFFECTIVE_SUPABASE_URL" ] && [ -n "$EFFECTIVE_SUPABASE_KEY" ]; then
  bash "$SCRIPT_DIR/validate_supabase_env.sh" "$EFFECTIVE_SUPABASE_URL" "$EFFECTIVE_SUPABASE_KEY"
fi

FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.1}"
FLUTTER_DIR="${FLUTTER_DIR:-$PWD/.vercel-flutter}"

if command -v flutter >/dev/null 2>&1; then
  FLUTTER_BIN="$(command -v flutter)"
else
  if [ -n "${VERCEL:-}" ]; then
    git config --global --add safe.directory '*'
  fi

  if ! command -v unzip >/dev/null 2>&1 && command -v dnf >/dev/null 2>&1; then
    dnf install -y unzip
  fi

  VERSION_MARKER="$FLUTTER_DIR/.vaya_flutter_version"
  CURRENT_VERSION=""
  if [ -f "$VERSION_MARKER" ]; then
    CURRENT_VERSION="$(cat "$VERSION_MARKER")"
  fi

  if [ ! -x "$FLUTTER_DIR/bin/flutter" ] || [ "$CURRENT_VERSION" != "$FLUTTER_VERSION" ]; then
    rm -rf "$FLUTTER_DIR"
    git clone --depth 1 --branch "$FLUTTER_VERSION" \
      https://github.com/flutter/flutter.git "$FLUTTER_DIR"
    printf '%s\n' "$FLUTTER_VERSION" > "$VERSION_MARKER"
  fi

  FLUTTER_BIN="$FLUTTER_DIR/bin/flutter"
fi

"$FLUTTER_BIN" --suppress-analytics --version
"$FLUTTER_BIN" --suppress-analytics config --enable-web --no-cli-animations
"$FLUTTER_BIN" --suppress-analytics precache --web
"$FLUTTER_BIN" --suppress-analytics pub get
