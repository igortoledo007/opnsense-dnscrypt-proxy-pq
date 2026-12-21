#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# Copyright (C) 2026 Igor Toledo
#
# install.sh            replace the dnscrypt-proxy binary and add Services: DNSCrypt-Proxy: Status
# install.sh --remove   put the original binary back and remove the page
#
# Run as root on the firewall, from the extracted release folder. Needs the os-dnscrypt-proxy
# plugin. The configuration is not touched.
set -eu
cd "$(dirname "$0")"
BIN=/usr/local/sbin/dnscrypt-proxy
CONF=/usr/local/etc/dnscrypt-proxy
die() { echo "install.sh: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || die "run as root"
[ "$(uname -s)-$(uname -m)" = FreeBSD-amd64 ] || die "built for FreeBSD amd64 only"
[ -x "$BIN" ] || die "$BIN not found: install the os-dnscrypt-proxy plugin first"
running() { pgrep -x dnscrypt-proxy >/dev/null 2>&1; }
page() { # page install|remove
	[ "$1" != remove ] || rm -rf /usr/local/opnsense/scripts/dnscryptstatus/__pycache__
	(cd src && find . -type f) | while read -r f; do
		t=/usr/local/${f#./}
		if [ "$1" = remove ]; then rm -f "$t"; rmdir -p "$(dirname "$t")" 2>/dev/null || :
		else mkdir -p "$(dirname "$t")"; m=644; [ -x "src/$f" ] && m=755; install -S -m $m -o root -g wheel "src/$f" "$t"; fi
	done
	rm -f /var/lib/php/tmp/opnsense_menu_cache.xml /var/lib/php/tmp/opnsense_acl_cache.json
	service configd restart >/dev/null
}

if [ "${1:-}" = --remove ]; then
	if [ -f "$BIN.orig" ]; then
		was=; running && was=1
		install -S -m 755 -o root -g wheel "$BIN.orig" "$BIN" && rm -f "$BIN.orig"
		[ -z "$was" ] || service dnscrypt-proxy onerestart >/dev/null 2>&1 || true
		echo "original binary restored: $("$BIN" -version)"
	else
		echo "no $BIN.orig: binary left as it is (pkg install -f dnscrypt-proxy2 brings the packaged one back)"
	fi
	rm -f "$CONF/key-exchange.json"
	page remove
	echo "page removed"
	exit 0
fi
[ $# -eq 0 ] || die "usage: install.sh [--remove]"

want=$(cut -d ' ' -f 1 dnscrypt-proxy.sha256)
[ "$(sha256 -q dnscrypt-proxy)" = "$want" ] || die "dnscrypt-proxy does not match dnscrypt-proxy.sha256"
new=$(./dnscrypt-proxy -version) || die "the new binary does not run here"
if [ -r "$CONF/dnscrypt-proxy.toml" ]; then
	./dnscrypt-proxy -check -config "$CONF/dnscrypt-proxy.toml" >/dev/null 2>&1 ||
		die "the new binary rejects $CONF/dnscrypt-proxy.toml, nothing changed"
fi
if [ "$(sha256 -q "$BIN")" != "$want" ]; then
	old=$("$BIN" -version 2>/dev/null || echo unknown)
	[ -f "$BIN.orig" ] || cp -p "$BIN" "$BIN.orig"
	was=; running && was=1
	install -S -m 755 -o root -g wheel dnscrypt-proxy "$BIN"
	if [ -n "$was" ]; then
		service dnscrypt-proxy onerestart >/dev/null 2>&1 || true
		sleep 3
		if ! running; then
			install -S -m 755 -o root -g wheel "$BIN.orig" "$BIN"; service dnscrypt-proxy onerestart >/dev/null 2>&1 || true
			die "the service did not start with the new binary: original put back"
		fi
	fi
	echo "dnscrypt-proxy $old -> $new (original kept as $BIN.orig)"
else
	echo "dnscrypt-proxy $new already installed"
fi
page install
echo "page installed: Services: DNSCrypt-Proxy: Status"
echo "if the menu entry does not show (os-cache plugin): configctl webgui restart"
