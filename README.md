# opnsense-dnscrypt-proxy-pq

[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=igortoledo007_opnsense-dnscrypt-proxy-pq&metric=alert_status)](https://sonarcloud.io/summary/new_code?id=igortoledo007_opnsense-dnscrypt-proxy-pq) [![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/igortoledo007/opnsense-dnscrypt-proxy-pq/badge)](https://scorecard.dev/viewer/?uri=github.com/igortoledo007/opnsense-dnscrypt-proxy-pq)

dnscrypt-proxy **2.1.22** for OPNsense, with post-quantum key exchange, and a page that shows which key exchange each
upstream server is using: **Services: DNSCrypt-Proxy: Status**.

![Services: DNSCrypt-Proxy: Status](screenshots/status.png)

OPNsense 26.7 ships dnscrypt-proxy 2.1.15. The post-quantum DNSCrypt mode (X-Wing) came in 2.1.17, and DoH servers that
offer it negotiate X25519MLKEM768. This repository has the build I run on my own firewall, for people who want to try
it without a build machine.

This is an experiment. It is **not** an official OPNsense or dnscrypt-proxy package, and it replaces a file that
belongs to the `dnscrypt-proxy2` package.

## Read this first

- **AI disclosure.** The patch and the page were written with the help of Claude (Anthropic), a mix of the Fable 5.2
  and Opus 5.5 models. I reviewed and tested them on my own firewall.
- **It depends on the servers you chose.** A resolver that does not offer a post-quantum key exchange stays classical.
  Nothing here changes your server list.
- **Updates undo it.** A firmware update that touches `dnscrypt-proxy2` puts 2.1.15 back, and the firmware health
  check reports the file as modified. The page then says that the proxy gives no key exchange data: run the installer
  again.
- **Take a configuration backup first** (System: Configuration: Backups) and try it on a test box if you have one.

## What is here

| File | What it is |
|---|---|
| Release `dnscrypt-proxy-pq-<version>-freebsd-amd64.tar.gz` | The binary (FreeBSD amd64, static, no cgo), the page and `install.sh`. |
| `patches/dnscrypt-proxy-2.1.22-pq-status.patch` | The only change to dnscrypt-proxy 2.1.22. |
| `src/` | The page: one controller, one view, one configd action, menu and ACL. Adds files only. |
| `install.sh` | Installs both, or with `--remove` puts everything back. |

The patch does two things:

1. Writes `key-exchange.json` in the configuration folder every 10 seconds: per server, the key exchange in use, the
   number of queries and the time of the last one. Counters only. No query name, no client address.
2. Accepts responses up to 65535 bytes on stream transports (TCP, DoH). Stock dnscrypt-proxy drops anything above 4096
   bytes; see [opnsense-dnssec-mldsa44](https://github.com/igortoledo007/opnsense-dnssec-mldsa44) for why that matters.

## Installation

Needs the `os-dnscrypt-proxy` plugin, already configured and working. On the firewall, as root (console or SSH,
option 8), one line:

```sh
fetch -o - https://raw.githubusercontent.com/igortoledo007/opnsense-dnscrypt-proxy-pq/main/get.sh | sh
```

[get.sh](get.sh) downloads the release, checks it against the checksum written in the script and runs the installer.
The same thing by hand:

```sh
V=2.1.22-2
cd /tmp
fetch https://github.com/igortoledo007/opnsense-dnscrypt-proxy-pq/releases/download/v$V/dnscrypt-proxy-pq-$V-freebsd-amd64.tar.gz
fetch https://github.com/igortoledo007/opnsense-dnscrypt-proxy-pq/releases/download/v$V/dnscrypt-proxy-pq-$V-freebsd-amd64.tar.gz.sha256
sha256 -q dnscrypt-proxy-pq-$V-freebsd-amd64.tar.gz; cat dnscrypt-proxy-pq-$V-freebsd-amd64.tar.gz.sha256   # the two sums must be equal
tar xzf dnscrypt-proxy-pq-$V-freebsd-amd64.tar.gz
sh dnscrypt-proxy-pq-$V-freebsd-amd64/install.sh
```

The installer checks the binary against its checksum, checks that it accepts your configuration, keeps the original as
`/usr/local/sbin/dnscrypt-proxy.orig`, restarts the service if it was running, and puts the original back if the
service does not start. The configuration is not changed.

Then open Services: DNSCrypt-Proxy: Status. With the `os-cache` plugin installed, the menu entry only shows after
`configctl webgui restart`.

To check from the shell:

```sh
dnscrypt-proxy -version                                   # 2.1.22
cat /usr/local/etc/dnscrypt-proxy/key-exchange.json       # appears after the first queries
```

## Removal

```sh
fetch -o - https://raw.githubusercontent.com/igortoledo007/opnsense-dnscrypt-proxy-pq/main/get.sh | sh -s -- --remove
```

or, from the unpacked release, `sh /tmp/dnscrypt-proxy-pq-$V-freebsd-amd64/install.sh --remove`.

This restores the original binary and removes the page. Without the `.orig` file,
`pkg install -f dnscrypt-proxy2` brings the packaged binary back.

## Build it yourself

Any machine with Go 1.27 or newer:

```sh
fetch https://github.com/DNSCrypt/dnscrypt-proxy/archive/refs/tags/2.1.22.tar.gz
tar xzf 2.1.22.tar.gz && cd dnscrypt-proxy-2.1.22
patch -p1 < ../patches/dnscrypt-proxy-2.1.22-pq-status.patch
cd dnscrypt-proxy && go test . && GOOS=freebsd GOARCH=amd64 CGO_ENABLED=0 go build -mod=vendor -trimpath -buildvcs=false
```

## Tested

| Component | Version |
|---|---|
| OPNsense | 26.7.11 (amd64), FreeBSD 15.1 |
| os-dnscrypt-proxy | 1.17 |
| dnscrypt-proxy | 2.1.22, built with Go 1.27.5 |

In use on one firewall, with Unbound in front, since 21 December 2026. Not tested on any other version or
architecture.

## Signature

Every release file has a detached Ed25519 signature beside it (`<file>.sig`), made with the key in
[igortoledo-pkg.pub](igortoledo-pkg.pub). SHA-256 of the public key (DER): `f4b8106502ac77152453e15664e876e3e3490d6225cbb8d5ab3df3dc4b52c521`.
The one-line installer checks it before installing. By hand, with the OpenSSL that ships with OPNsense:

```sh
openssl pkeyutl -verify -rawin -pubin -inkey igortoledo-pkg.pub -in <file> -sigfile <file>.sig
```

## License

The page and `install.sh`: BSD 2-Clause (`LICENSE`). The patch and the binary: ISC, like dnscrypt-proxy
(`LICENSE.dnscrypt-proxy`), copyright Frank Denis and contributors.

Our community is crucial in shaping the ongoing development of our open-source OPNsense® software products.
