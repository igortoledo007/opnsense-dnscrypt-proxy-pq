{#
 # SPDX-License-Identifier: BSD-2-Clause
 # Copyright (C) 2026 Igor Toledo
 #}
<style>
    #ds-tree ul { list-style: none; margin: 0; padding-left: 1.4em; }
    #ds-tree > ul { padding-left: 0; }
    #ds-tree ul ul { border-left: 1px solid rgba(128, 128, 128, .5); margin-left: .6em; padding-left: 1em; }
    #ds-tree li { padding: .15em 0; overflow-wrap: anywhere; }
</style>
<script>
    $(document).ready(function() {
        const L = {
            running: "{{ lang._('DNSCrypt-Proxy running') }}", stopped: "{{ lang._('DNSCrypt-Proxy is not running') }}",
            silent: "{{ lang._('No current data: this build of dnscrypt-proxy does not report the key exchange, or it has just started') }}",
            lost: "{{ lang._('No answer from the firewall; what is below may be out of date') }}", read: "{{ lang._('read') }}",
            nodata: "{{ lang._('no data yet: not checked since the proxy started, or left out by its filters') }}",
            failing: "{{ lang._('the last check of this server failed') }}", mixed: "{{ lang._('some queries went out classical') }}",
            total: "{{ lang._('Post-quantum queries') }}", none: "{{ lang._('no query yet') }}", of: "{{ lang._('of') }}",
            kex: "{{ lang._('Key exchange') }}", pq: "{{ lang._('post-quantum') }}", classical: "{{ lang._('classical') }}", unknown: "{{ lang._('unknown') }}",
            rtt: "{{ lang._('Latency when last checked') }}", answer: "{{ lang._('Average answer time') }}",
            speed: "{{ lang._('Average answer time') }}", vs: "{{ lang._('classical') }}",
            speednote: "{{ lang._('by the key exchange of the server now; the servers differ, so this compares them, not the algorithms alone') }}", queries: "{{ lang._('Queries') }}", used: "{{ lang._('Last use') }}", ago: "{{ lang._('ago') }}",
            up: "{{ lang._('up for') }}", failed: "{{ lang._('The status could not be read') }}"
        };
        const icon = function(level) {
            const m = {ok: 'fa-check-circle text-success', warn: 'fa-exclamation-circle text-warning', bad: 'fa-times-circle text-danger', off: 'fa-circle-o text-muted'};
            return $('<span class="fa fa-fw"></span>').addClass(m[level]);
        };
        $(function() { $('#ds-lost').text(L.lost); });
        const age = function(s) { return s < 120 ? s + ' s' : (s < 7200 ? Math.floor(s / 60) + ' min' : Math.floor(s / 3600) + ' h'); };
        /* text() everywhere: names are never treated as HTML */
        const node = function(level, title, detail) {
            const li = $('<li></li>').append(icon(level), ' ', $('<strong></strong>').text(title));
            if (detail) { li.append(' ', $('<small></small>').text(detail)); }
            return li;
        };
        /* a failed read keeps the last tree, marked as old: an empty page would hide what was known */
        let busy = false, good = 0, fails = 0, asked = 0;
        /* old = two reads in a row failed, or one has been waiting for 15 s; a hidden tab reads nothing and is not "old" */
        const stamp = function() {
            const old = fails >= 2 || (busy && Date.now() - asked > 15000) || (good === 0 && fails > 0);
            $('#ds-read').text(good ? L.read + ' ' + new Date(good).toLocaleTimeString() : '').toggleClass('text-danger', old);
            $('#ds-lost').toggle(old);
            $('#ds-tree').css('opacity', old ? .5 : 1);
        };
        const tree = function() {
            if (busy) { return; }
            busy = true; asked = Date.now();
            ajaxGet('/api/dnscryptstatus/service/tree', {}, function(d) {
                busy = false;
                const root = $('<ul></ul>');
                if (!d || d.status !== 'ok' || !Array.isArray(d.servers)) {
                    fails += 1;
                    stamp();
                    return;
                }
                good = Date.now(); fails = 0;
                const top = node(d.running ? 'ok' : 'bad', d.running ? L.running : L.stopped, d.reported ? d.version + ' · ' + L.up + ' ' + age(d.uptime) : '');
                const kids = $('<ul></ul>');
                root.append(top);
                if (d.running && !d.reported) { kids.append(node('warn', L.silent)); }
                if (d.reported) {
                    kids.append(node(!d.queries ? 'off' : (d.pq_queries === d.queries ? 'ok' : 'warn'), L.total,
                        !d.queries ? L.none : d.pq_share + '% · ' + d.pq_queries + ' ' + L.of + ' ' + d.queries));
                    if (d.pq_ms !== null) {
                        kids.append(node('off', L.speed, L.pq + ' ' + d.pq_ms + ' ms' + (d.classical_ms !== null ? ' · ' + L.vs + ' ' + d.classical_ms + ' ms' : '') + ' · ' + L.speednote));
                    }
                    d.servers.forEach(function(s) {
                        if (!s.known) { kids.append(node('off', s.name, L.nodata)); return; }
                        const li = node(s.failed ? 'bad' : (s.post_quantum ? 'ok' : 'warn'), s.name, s.proto + (s.failed ? ' · ' + L.failing : ''));
                        li.append($('<ul></ul>').append(
                            node(s.post_quantum ? 'ok' : 'warn', L.kex, s.key_exchange ? s.key_exchange + ' · ' + (s.post_quantum ? L.pq : L.classical) : L.unknown),
                            node(s.queries && s.pq_queries !== s.queries && s.post_quantum ? 'warn' : 'off', L.queries, !s.queries ? '0' : s.queries + ' · ' + s.share + '%'
                                + (s.pq_queries !== s.queries && s.post_quantum ? ' · ' + L.mixed : '')),
                            node('off', L.used, s.last_use === null ? L.none : age(s.last_use) + ' ' + L.ago),
                            node('off', L.answer, s.answer_ms === null ? L.none : s.answer_ms + ' ms'),
                            node('off', L.rtt, s.rtt + ' ms')));
                        kids.append(li);
                    });
                }
                top.append(kids);
                $('#ds-tree').empty().append(root);
                stamp();
            });
        };
        tree();
        setInterval(function() { if (!document.hidden) { tree(); } stamp(); }, 10000);
        document.addEventListener('visibilitychange', function() { if (!document.hidden) { tree(); } });
    });
</script>
<div class="content-box">
    <div class="col-md-12 __mt __mb">
        <div id="ds-lost" class="alert alert-warning" role="alert" style="display:none"></div>
        <div id="ds-tree"></div>
        <small>{{ lang._('Counted since the proxy started, per query sent to a server. Answers from the cache are not counted. Percentages are rounded down. No query name is recorded here.') }} <span id="ds-read"></span></small>
    </div>
</div>
