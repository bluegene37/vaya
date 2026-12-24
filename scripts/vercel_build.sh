#!/usr/bin/env bash
# Gene - Dec, 8, 2026: build Flutter web admin bundle for Vercel
set -euo pipefail

export CI=true
export FLUTTER_SUPPRESS_ANALYTICS=true

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FLUTTER_DIR="${FLUTTER_DIR:-$PWD/.vercel-flutter}"

EFFECTIVE_SUPABASE_URL="${SUPABASE_URL:-${NEXT_PUBLIC_SUPABASE_URL:-}}"
EFFECTIVE_SUPABASE_KEY="${SUPABASE_ANON_KEY:-${SUPABASE_PUBLISHABLE_KEY:-${NEXT_PUBLIC_SUPABASE_ANON_KEY:-${NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY:-}}}}"

# Reject partial config so we never ship a half-configured bundle.
if { [ -n "$EFFECTIVE_SUPABASE_URL" ] && [ -z "$EFFECTIVE_SUPABASE_KEY" ]; } || \
   { [ -z "$EFFECTIVE_SUPABASE_URL" ] && [ -n "$EFFECTIVE_SUPABASE_KEY" ]; }; then
  echo "Error: Both SUPABASE_URL and SUPABASE_ANON_KEY must be set together." >&2
  exit 1
fi

if [ -z "$EFFECTIVE_SUPABASE_URL" ] && [ -z "$EFFECTIVE_SUPABASE_KEY" ]; then
  if [ -n "${VERCEL:-}" ] && [ "${ALLOW_UNCONFIGURED_SUPABASE:-0}" != "1" ]; then
    echo "Error: Missing SUPABASE_URL and SUPABASE_ANON_KEY." >&2
    echo "Add SUPABASE_URL and SUPABASE_ANON_KEY in Vercel Project Settings -> Environment Variables." >&2
    exit 1
  fi
  echo "Warning: SUPABASE_URL and SUPABASE_ANON_KEY are not set; build will show the unconfigured setup screen." >&2
fi

# Gene - Dec, 24, 2026: reject insecure URLs or privileged keys before compiling web bundle
if [ -n "$EFFECTIVE_SUPABASE_URL" ] && [ -n "$EFFECTIVE_SUPABASE_KEY" ]; then
  bash "$SCRIPT_DIR/validate_supabase_env.sh" "$EFFECTIVE_SUPABASE_URL" "$EFFECTIVE_SUPABASE_KEY"
fi

if command -v flutter >/dev/null 2>&1; then
  FLUTTER_BIN="$(command -v flutter)"
elif [ -x "$FLUTTER_DIR/bin/flutter" ]; then
  FLUTTER_BIN="$FLUTTER_DIR/bin/flutter"
else
  bash "$SCRIPT_DIR/vercel_install.sh"
  FLUTTER_BIN="$FLUTTER_DIR/bin/flutter"
fi

BUILD_ARGS=(build web --release --base-href /)
if [ -n "$EFFECTIVE_SUPABASE_URL" ] && [ -n "$EFFECTIVE_SUPABASE_KEY" ]; then
  BUILD_ARGS+=(
    "--dart-define=SUPABASE_URL=$EFFECTIVE_SUPABASE_URL"
    "--dart-define=SUPABASE_ANON_KEY=$EFFECTIVE_SUPABASE_KEY"
  )
fi

"$FLUTTER_BIN" --suppress-analytics "${BUILD_ARGS[@]}"
