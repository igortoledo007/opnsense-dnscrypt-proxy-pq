#!/bin/sh
# dnscrypt-proxy 2.1.22 with post-quantum key exchange and the Status page, for OPNsense:
# fetch the release, check its checksum and signature, run its installer.
#   fetch -o - https://raw.githubusercontent.com/igortoledo007/opnsense-dnscrypt-proxy-pq/main/get.sh | sh
# Undo:
#   fetch -o - https://raw.githubusercontent.com/igortoledo007/opnsense-dnscrypt-proxy-pq/main/get.sh | sh -s -- --remove

main() {
	V=2.1.22-2
	SUM=c529ad039b6c0d76c56069d9b3180dc4e44123020a35246bf1a4144b16d883bf
	BASE=${DPQ_BASE:-https://github.com/igortoledo007/opnsense-dnscrypt-proxy-pq/releases/download/v$V}
	N=dnscrypt-proxy-pq-$V-freebsd-amd64

	[ "$(id -u)" = 0 ] || { echo "run this as root" >&2; exit 1; }
	[ -x /usr/local/sbin/opnsense-version ] || { echo "this is not an OPNsense system" >&2; exit 1; }
	[ "$(uname -m)" = amd64 ] || { echo "this build is for amd64 only" >&2; exit 1; }

	T=$(mktemp -d /tmp/dnscrypt-pq.XXXXXX) || exit 1
	trap 'rm -rf "$T"' EXIT
	fetch -q -o "$T/$N.tar.gz" "$BASE/$N.tar.gz" || { echo "download failed, nothing changed" >&2; exit 1; }
	[ "$(sha256 -q "$T/$N.tar.gz")" = "$SUM" ] || { echo "checksum mismatch, nothing changed" >&2; exit 1; }
	cat > "$T/key.pub" <<'K'
-----BEGIN PUBLIC KEY-----
MCowBQYDK2VwAyEAREC5dtDOdk/MozojF0euFaIPoYYZGL3adwAAQ+egTV8=
-----END PUBLIC KEY-----
K
	fetch -q -o "$T/$N.tar.gz.sig" "$BASE/$N.tar.gz.sig" || { echo "signature download failed, nothing changed" >&2; exit 1; }
	openssl pkeyutl -verify -rawin -pubin -inkey "$T/key.pub" -in "$T/$N.tar.gz" -sigfile "$T/$N.tar.gz.sig" >/dev/null 2>&1 ||
		{ echo "signature check failed, nothing changed" >&2; exit 1; }
	echo "signature ok (Ed25519 key f4b8106502ac77152453e15664e876e3e3490d6225cbb8d5ab3df3dc4b52c521)"
	tar xzf "$T/$N.tar.gz" -C "$T" || exit 1
	sh "$T/$N/install.sh" "$@" || exit 1
	if pkg info -e os-cache; then configctl webgui restart >/dev/null 2>&1; fi
}

main "$@"
