#!/usr/bin/env bash
# Gene - Dec, 24, 2026: block non-HTTPS Supabase URLs and secret/service_role keys at build time
set -euo pipefail

URL="${1:-${EFFECTIVE_SUPABASE_URL:-}}"
KEY="${2:-${EFFECTIVE_SUPABASE_KEY:-}}"

if [ -z "$URL" ] && [ -z "$KEY" ]; then
  exit 0
fi

# Allow plain HTTP only for local dev when not building on Vercel.
if [[ "$URL" == https://* ]]; then
  :
elif [ -z "${VERCEL:-}" ] && { [[ "$URL" == http://localhost* ]] || [[ "$URL" == http://127.0.0.1* ]]; }; then
  :
else
  echo "Error: SUPABASE_URL must use https:// (got an invalid or insecure URL)." >&2
  exit 1
fi

if [[ "$KEY" == sb_secret_* ]] || [[ "$KEY" == sbp_* ]]; then
  echo "Error: Refusing to bundle a privileged Supabase key (sb_secret_ or sbp_). Use the public anon/publishable key." >&2
  exit 1
fi

if [[ "$KEY" == *.*.* ]]; then
  if command -v python3 >/dev/null 2>&1; then
    VAYA_CHECK_KEY="$KEY" python3 - <<'PY'
import base64, json, os, sys
key = os.environ.get("VAYA_CHECK_KEY", "").strip()
parts = key.split(".")
if len(parts) == 3:
    try:
        pad = "=" * (-len(parts[1]) % 4)
        payload = json.loads(base64.urlsafe_b64decode(parts[1] + pad).decode("utf-8"))
    except Exception:
        sys.exit(0)
    if isinstance(payload, dict) and payload.get("role") in ("service_role", "supabase_admin"):
        print("Error: Refusing to bundle a privileged JWT role. Use the public anon/publishable key.", file=sys.stderr)
        sys.exit(1)
PY
  elif command -v node >/dev/null 2>&1; then
    VAYA_CHECK_KEY="$KEY" node - <<'JS'
const key = (process.env.VAYA_CHECK_KEY || '').trim();
const parts = key.split('.');
if (parts.length === 3) {
  try {
    const raw = parts[1].replace(/-/g, '+').replace(/_/g, '/');
    const pad = '='.repeat((4 - (raw.length % 4)) % 4);
    const payload = JSON.parse(Buffer.from(raw + pad, 'base64').toString('utf8'));
    if (payload && (payload.role === 'service_role' || payload.role === 'supabase_admin')) {
      console.error('Error: Refusing to bundle a privileged JWT role. Use the public anon/publishable key.');
      process.exit(1);
    }
  } catch (_) {}
}
JS
  fi
fi
