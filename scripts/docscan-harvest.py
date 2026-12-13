#!/usr/bin/env python3
"""Harvest vendor command-reference pages for the option-keyword table.

Usage: docscan-harvest.py SITE [OUTDIR]
  SITE   ad (help.autodesk.com) or bx (help.bricsys.com)
  OUTDIR default build/docscan

Polite, resumable crawler: one request per second per site, raw pages
cached gzipped under OUTDIR/raw/SITE/VERSION/LANG/KEY.html.gz, one JSON
line per fetch in OUTDIR/SITE-status.jsonl.  Re-running skips what is
already settled (200/404/410).

Phase 1 fetches every command of the reference language at the newest
version; phase 2 fetches the other (version, language) pairs only for the
commands whose phase-1 page (or the inventory) shows options.

Only the cached pages are stored here; scripts/docscan-extract.py keeps
the option names (facts), never the prose.
"""
import gzip, json, os, re, sys, time, urllib.request, urllib.error

INVENTORY = 'autolisp-spec/documentation/commands-inventory.sexp'
UA = 'Mozilla/5.0 (compatible; clautolisp-docscan)'

AD_VERSIONS = ['2027', '2026', '2022', '2025', '2024', '2023', '2021']
AD_LANGS = ['ENU', 'FRA', 'DEU', 'ESP', 'ITA', 'JPN', 'KOR', 'CHS', 'CHT',
            'PTB', 'RUS', 'CSY', 'PLK', 'HUN']
BX_VERSIONS = ['V27', 'V26', 'V25']
BX_LANGS = ['EN_US', 'FR_FR', 'DE_DE', 'ES_ES', 'IT_IT', 'JA_JP', 'PT_BR',
            'PL_PL']
SETTLED = {200, 404, 410}


def log(*a):
    print(time.strftime('%H:%M:%S'), *a, flush=True)


class Fetcher:
    def __init__(self, outdir, site):
        self.outdir, self.site = outdir, site
        self.status_path = os.path.join(outdir, site + '-status.jsonl')
        self.status = {}
        if os.path.exists(self.status_path):
            with open(self.status_path, encoding='utf-8') as f:
                for line in f:
                    try:
                        r = json.loads(line)
                    except ValueError:
                        continue
                    self.status[(r['ver'], r['lang'], r['key'])] = r
        self.last = 0.0
        self.fetched = 0

    def path(self, ver, lang, key):
        safe = re.sub(r'[^A-Za-z0-9._-]', '_', key)
        return os.path.join(self.outdir, 'raw', self.site, ver, lang,
                            safe + '.html.gz')

    def cached(self, ver, lang, key):
        p = self.path(ver, lang, key)
        if os.path.exists(p):
            with gzip.open(p, 'rt', encoding='utf-8') as f:
                return f.read()
        return None

    def settled(self, ver, lang, key):
        r = self.status.get((ver, lang, key))
        return r is not None and r['status'] in SETTLED

    def http(self, url):
        delay = 1.0 - (time.time() - self.last)
        if delay > 0:
            time.sleep(delay)
        self.last = time.time()
        req = urllib.request.Request(url, headers={'User-Agent': UA})
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.status, r.read().decode('utf-8', 'replace')
        except urllib.error.HTTPError as e:
            return e.code, ''
        except Exception as e:  # network trouble: not settled, retried
            return 'ERR:' + type(e).__name__, ''

    def get(self, ver, lang, key, url):
        """Return the page text, '' when absent; fetch when not settled."""
        if self.settled(ver, lang, key):
            if self.status[(ver, lang, key)]['status'] == 200:
                return self.cached(ver, lang, key) or ''
            return ''
        for backoff in (0, 10, 60, 300):
            if backoff:
                time.sleep(backoff)
            st, text = self.http(url)
            if st in SETTLED or st == 403:
                break
            if st == 429 or (isinstance(st, int) and st >= 500) \
               or isinstance(st, str):
                log('retry', st, url)
                continue
            break
        if st == 200:
            p = self.path(ver, lang, key)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with gzip.open(p + '.tmp', 'wt', encoding='utf-8') as f:
                f.write(text)
            os.replace(p + '.tmp', p)
        rec = {'ver': ver, 'lang': lang, 'key': key, 'url': url,
               'status': st, 'bytes': len(text), 't': int(time.time())}
        self.status[(ver, lang, key)] = rec
        with open(self.status_path, 'a', encoding='utf-8') as f:
            f.write(json.dumps(rec) + '\n')
        self.fetched += 1
        if self.fetched % 100 == 0:
            log(self.site, 'fetched', self.fetched, 'last', ver, lang, key)
        return text if st == 200 else ''


def inventory():
    s = open(INVENTORY, encoding='utf-8').read()
    ad, bx = {}, {}
    for e in s.split('\n(:name ')[1:]:
        opts = not re.search(r':options NIL', e)
        m = re.search(r':source-autocad "[^"]*/(GUID-[0-9A-Fa-f-]+)\.htm"', e)
        if m:
            ad[m.group(1)] = ad.get(m.group(1), False) or opts
        m = re.search(r':source-bricscad "[^"]*_commandreference--CMD_([^/"]+)/', e)
        if m:
            bx[m.group(1)] = bx.get(m.group(1), False) or opts
    return ad, bx


def ad_items(text):
    return len(re.findall(r'<div class="section" id="[^"]+"><h3', text)) + \
        len(re.findall(r'<dt class="dt dlterm" id="', text))


def bx_items(text):
    return len(re.findall(r'<dl class=\\?"dl\\?" id=\\?"CMD_', text))


def ad_url(ver, lang, guid):
    return ('https://help.autodesk.com/cloudhelp/%s/%s/AutoCAD-Core/files/%s.htm'
            % (ver, lang, guid))


def bx_url(ver, lang, key):
    if key.startswith('new:'):
        return ('https://help.bricsys.com/%s/document/command-reference/%s?version=%s'
                % (lang.lower().replace('_', '-'), key[4:], ver))
    return ('https://help.bricsys.com/document/_commandreference--CMD_%s/%s/%s'
            % (key, ver, lang))


def bx_sitemap_keys(fetcher, known):
    """Commands listed in the current Bricsys sitemap but absent from the
    inventory, keyed 'new:<letter>/<slug>'."""
    idx = fetcher.get('sitemap', 'all', 'index',
                      'https://help.bricsys.com/static/sitemaps/result-sitemap.xml')
    keys = []
    for loc in re.findall(r'<loc>([^<]*_commandreference[^<]*)</loc>', idx):
        sm = fetcher.get('sitemap', 'all', loc.rsplit('/', 1)[1], loc)
        for m in re.finditer(r'<loc>https://help\.bricsys\.com/en-us/document/'
                             r'command-reference/([^/<]+)/([^/<?]+)</loc>', sm):
            slug = m.group(2)
            base = slug[:-len('-command')] if slug.endswith('-command') else slug
            if base not in known and base.lower() not in known:
                keys.append('new:%s/%s' % (m.group(1), slug))
    return sorted(set(keys))


def run(site, outdir):
    os.makedirs(outdir, exist_ok=True)
    f = Fetcher(outdir, site)
    ad, bx = inventory()
    if site == 'ad':
        versions, langs, inv, url, items = AD_VERSIONS, AD_LANGS, ad, ad_url, ad_items
        keys = sorted(inv)
    else:
        versions, langs, inv, url, items = BX_VERSIONS, BX_LANGS, bx, bx_url, bx_items
        keys = sorted(inv)
        extra = bx_sitemap_keys(f, set(inv))
        log('bx sitemap-only commands:', len(extra))
        keys += extra
    ref = langs[0]
    log(site, 'phase 1:', len(keys), 'commands, reference', ref)
    with_opts = []
    for k in keys:
        n = 0
        for v in versions[:2]:   # newest; previous when the newest lacks it
            text = f.get(v, ref, k, url(v, ref, k))
            if text:
                n = items(text)
                break
        if n or inv.get(k):
            with_opts.append(k)
    log(site, 'phase 2:', len(with_opts), 'commands with options')
    with open(os.path.join(outdir, site + '-with-options.txt'), 'w') as o:
        o.write('\n'.join(with_opts) + '\n')
    for v in versions:
        for lang in langs:
            for k in with_opts:
                f.get(v, lang, k, url(v, lang, k))
            log(site, 'done', v, lang)
    log(site, 'COMPLETE; fetched this run:', f.fetched)


if __name__ == '__main__':
    run(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else 'build/docscan')
