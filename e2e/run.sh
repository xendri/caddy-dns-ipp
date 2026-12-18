#!/usr/bin/env bash
# End-to-end test: builds Caddy with this module and obtains a certificate from
# the Let's Encrypt staging CA through the IP-Projects DNS-01 challenge.
#
# Required environment:
#   IPP_API_TOKEN    ACME API key from the IP-Projects customer portal
#   IPP_TEST_DOMAIN  name to get a certificate for, e.g. "*.ipp-e2e.example.com"
#                    (a name below the zone apex exercises the zone/domain split)
# Optional:
#   LIBDNS_IPP_PATH  local libdns-ipp checkout to build against
#                    (default: ../libdns-ipp next to this repo, if present)
#   E2E_TIMEOUT      seconds to wait for the certificate (default 600)
set -euo pipefail

: "${IPP_API_TOKEN:?set IPP_API_TOKEN}"
: "${IPP_TEST_DOMAIN:?set IPP_TEST_DOMAIN, e.g. *.ipp-e2e.example.com}"

repo=$(cd "$(dirname "$0")/.." && pwd)
libdns=${LIBDNS_IPP_PATH:-$repo/../libdns-ipp}
timeout=${E2E_TIMEOUT:-600}

work=$(mktemp -d)
caddy_pid=
cleanup() {
	[ -n "$caddy_pid" ] && kill "$caddy_pid" 2>/dev/null && wait "$caddy_pid" 2>/dev/null
	rm -rf "$work"
}
trap cleanup EXIT

build_args=(--output "$work/caddy" --with "github.com/xendri/caddy-dns-ipp=$repo")
if [ -d "$libdns" ]; then
	echo "building against local libdns-ipp: $(cd "$libdns" && pwd)"
	build_args+=(--with "github.com/xendri/libdns-ipp=$(cd "$libdns" && pwd)")
fi
echo "building caddy..."
xcaddy build "${build_args[@]}"
"$work/caddy" list-modules | grep -qx 'dns.providers.ipp' || { echo "FAIL: module not in build"; exit 1; }

export E2E_STORAGE="$work/storage"
log="$work/caddy.log"
echo "requesting staging certificate for $IPP_TEST_DOMAIN (timeout ${timeout}s)..."
"$work/caddy" run --config "$repo/e2e/Caddyfile" --adapter caddyfile >"$log" 2>&1 &
caddy_pid=$!

for ((i = 0; i < timeout; i += 2)); do
	if grep -q '"certificate obtained successfully"' "$log"; then
		echo "PASS: certificate obtained for $IPP_TEST_DOMAIN"
		exit 0
	fi
	if grep -q '"could not get certificate from issuer"' "$log" || ! kill -0 "$caddy_pid" 2>/dev/null; then
		break
	fi
	sleep 2
done

echo "FAIL: no certificate for $IPP_TEST_DOMAIN; relevant log lines:"
grep -E '"level":"(warn|error)"|obtain|challenge|solver' "$log" | tail -20
exit 1
