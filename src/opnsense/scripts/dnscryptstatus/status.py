#!/usr/local/bin/python3
# SPDX-License-Identifier: BSD-2-Clause
# Copyright (C) 2026 Igor Toledo
"""Servers of dnscrypt-proxy and the key exchange each one uses, as JSON.
Reads only what the proxy wrote itself (counters per server); asks nobody.
Percentages are rounded down: 100 means every single query."""
import json
import os
import time
import tomllib

CONF = '/usr/local/etc/dnscrypt-proxy'
PIDFILE = '/var/run/dnscrypt-proxy.pid'


def running():
    try:
        with open(PIDFILE) as f:
            pid = int(f.read())
        os.kill(pid, 0)
        return pid
    except (OSError, ValueError):
        return 0


def load(name, reader, mode):
    try:
        with open(f'{CONF}/{name}', mode) as f:
            return reader(f)
    except (OSError, ValueError):
        return {}


pid, now = running(), int(time.time())
state = load('key-exchange.json', json.load, 'r')
STALE = 45     # the proxy writes every 10 s


def number(value):
    return value if isinstance(value, int) and not isinstance(value, bool) and value >= 0 else 0


# A file left by an earlier process, by a build that does not report, or one that
# stopped being written says nothing: better no data than old data shown as current.
updated = number(state.get('updated')) if isinstance(state, dict) else 0
reported = bool(pid) and isinstance(state, dict) and state.get('pid') == pid and -5 <= now - updated <= STALE
servers = state.get('servers') if reported and isinstance(state.get('servers'), dict) else {}
servers = {k: v for k, v in servers.items() if isinstance(v, dict)}
wanted = load('dnscrypt-proxy.toml', tomllib.load, 'rb').get('server_names') or []
total = sum(number(s.get('queries')) for s in servers.values())
pq = sum(min(number(s.get('pq_queries')), number(s.get('queries'))) for s in servers.values())
rows = []
for name in [str(x) for x in wanted] + sorted(set(servers) - {str(x) for x in wanted}):
    s = servers.get(name)
    if s is None:
        rows.append({'name': name, 'known': False})
        continue
    queries, last = number(s.get('queries')), number(s.get('last_use'))
    rows.append({
        'name': name, 'known': True, 'failed': s.get('failed') is True, 'proto': str(s.get('proto', '')),
        'key_exchange': str(s.get('key_exchange', '')), 'post_quantum': s.get('post_quantum') is True,
        'rtt': number(s.get('rtt')), 'queries': queries,
        'answer_ms': round(number(s.get('time_us')) / queries / 1000, 1) if queries else None, 'pq_queries': min(number(s.get('pq_queries')), queries),
        'share': 100 * queries // total if total else None, 'last_use': max(0, now - last) if last else None})
def mean(want):
    # a server whose key exchange is not known is in neither group
    group = [s for s in servers.values() if s.get('key_exchange') and (s.get('post_quantum') is True) == want]
    q = sum(number(s.get('queries')) for s in group)
    return round(sum(number(s.get('time_us')) for s in group) / q / 1000, 1) if q else None


print(json.dumps({
    'pq_ms': mean(True), 'classical_ms': mean(False),
    'status': 'ok', 'running': bool(pid), 'reported': reported, 'version': str(state.get('version', '')) if reported else '',
    'uptime': max(0, now - number(state.get('started'))) if reported else None, 'age': now - updated if reported else None,
    'queries': total, 'pq_queries': pq, 'pq_share': 100 * pq // total if total else None, 'servers': rows}))
