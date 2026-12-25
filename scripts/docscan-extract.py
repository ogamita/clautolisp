#!/usr/bin/env python3
"""Build autolisp-spec/documentation/option-keywords.sexp from the pages
cached by scripts/docscan-harvest.py and the measured fr_FR pairs.

Usage: docscan-extract.py [DOCSCAN-DIR] [OUTPUT] [--stats] [--versions=V,...]
  --versions  only these harvested versions (2022,2026,27...): leave out a
              version whose harvest is not complete

Pairing is exact: both vendors give every option element a stable id
(Autodesk: the <div class="section" id> of an <h3> option heading, or the
<dt id> of a definition term; Bricsys: the <dl id="CMD_<cmd>__dl_..">)
which is the same in every language and version of a page.  The
international keyword is the English (ENU / EN_US) label of the id, the
local keyword the label of the same id in the locale's page.

Only option names are kept (facts), never the vendors' prose.
"""
import gzip, html, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

AD_LOCALES = {'FRA': 'fr_FR', 'DEU': 'de_DE', 'ESP': 'es_ES', 'ITA': 'it_IT',
              'JPN': 'ja_JP', 'KOR': 'ko_KR', 'CHS': 'zh_CN', 'CHT': 'zh_TW',
              'PTB': 'pt_BR', 'RUS': 'ru_RU', 'CSY': 'cs_CZ', 'PLK': 'pl_PL',
              'HUN': 'hu_HU'}
BX_LOCALES = {'FR_FR': 'fr_FR', 'DE_DE': 'de_DE', 'ES_ES': 'es_ES',
              'IT_IT': 'it_IT', 'JA_JP': 'ja_JP', 'PT_BR': 'pt_BR',
              'PL_PL': 'pl_PL'}
MEASURED_FILE = 'clautolisp/cadtui/data/locale/fr_FR/option-keyword.sexp'
MEASURED = {'locale': 'fr_FR', ':AUTOCAD': 2022, ':BRICSCAD': 25}
# Pairs measured on an English and a localised install of one version
# (scripts/optkw-probe-pair.py): applied after MEASURED_FILE, at their version.
PAIRED_FILES = ['probe-results/optkw/fr_FR/bricscad-v27-windows-deeper-paired.sexp',
                'probe-results/optkw/fr_FR/bricscad-v27-windows-paired.sexp',
                'probe-results/optkw/fr_FR/autocad-2022-windows-prompts-paired.sexp',
                'probe-results/optkw/fr_FR/autocad-2022-console-paired.sexp',
                'probe-results/optkw/fr_FR/autocad-2022-console-values-paired.sexp',
                'probe-results/optkw/fr_FR/bricscad-v25-windows-values-paired.sexp']
INVENTORY = 'autolisp-spec/documentation/commands-inventory.sexp'

# English prompt headings, not keywords (the docs mix both).
PROMPT_START = re.compile(
    r'^(enter|select|specify|pick|press|type|choose|click|define|indicate|'
    r'first|second|third|next|base|opposite|other|corner|objects? to|'
    r'point|start|end|location|insertion|destination|displacement|'
    r'distance from|to point|from point|object selection|'
    r'option|options|confirm|accept|is this)\b', re.I)


def clean(s):
    s = html.unescape(re.sub(r'<[^>]+>', '', s))
    s = re.sub(r'\s+', ' ', s).strip()
    s = re.sub(r'^\[(.*)\]$', r'\1', s).strip()          # JPN "[通過点(T)]"
    return s.rstrip(':：').strip()


def json_unescape(s):
    try:
        return json.loads('"' + s + '"')
    except ValueError:
        return s


def ad_extract(text):
    m = re.search(r'<h1>\s*(.*?)</h1>', text, re.S)
    title = clean(m.group(1)) if m else ''
    items = []
    for m in re.finditer(r'<div class="section" id="([^"]+)"><h3 class="title '
                         r'sectiontitle">(.*?)</h3>|<dt class="dt dlterm" '
                         r'id="([^"]+)">(.*?)</dt>', text, re.S):
        if m.group(1):
            items.append((m.group(1).split('__')[-1], 'h3', clean(m.group(2))))
        else:
            items.append((m.group(3).split('__')[-1], 'dt', clean(m.group(4))))
    return title, items


def bx_html(text):
    """The page's HTML: Bricsys embeds it in JSON strings (escaped quotes,
    \\u003c ...), sometimes twice; decode each distinct one that holds
    option terms, and keep any plain HTML too."""
    parts, seen = [], set()
    for m in re.finditer(r'"((?:[^"\\]|\\.){200,})"', text):
        raw = m.group(1)
        if 'dlterm' not in raw or raw in seen:
            continue
        seen.add(raw)
        parts.append(json_unescape(raw))
    if not parts:
        parts.append(text)
    return '\n'.join(parts)


def bx_extract(text):
    m = re.search(r'"title":"((?:[^"\\]|\\.)*)"', text)
    title = clean(json_unescape(m.group(1))) if m else ''
    html_text = bx_html(text)
    items, pos = [], 0
    for m in re.finditer(r'(<dl class="dl" id="(CMD_[^"]+)">\s*)?'
                         r'<dt class="dt dlterm"[^>]*>(.*?)</dt>', html_text, re.S):
        if m.group(2):
            iid = m.group(2)
        else:
            iid = 'pos:%d' % pos     # no id: paired by position (see build)
            pos += 1
        items.append((iid, 'dt', clean(m.group(3))))
    return title, items


def command_name(title):
    """'OFFSET (Command)', 'OFFSET command', 'TREX (Express Tool)' ->
    '_OFFSET'; None when the English title names no command."""
    m = re.match(r'^([-+]?[A-Z0-9][A-Z0-9_.+-]*)(?:\s|$)', title)
    if not m or not re.search(r'command|express tool|experimental', title, re.I):
        return None
    return '_' + m.group(1)


def intl_label(label):
    """The international keyword of an English heading: a trailing
    parenthetical that is not an abbreviation is dropped
    ('No (Detailed plot configuration)' -> 'No')."""
    m = re.match(r'^(.*\S)\s*\(([^()]*)\)$', label)
    if m and not re.fullmatch(r'[A-Z0-9?]+', m.group(2)):
        return m.group(1)
    return label


def load_pages(docscan, site):
    """{(ver, lang, key): (title, items)} for every cached 200 page."""
    out = {}
    path = os.path.join(docscan, site + '-status.jsonl')
    seen = {}
    with open(path, encoding='utf-8') as f:
        for line in f:
            r = json.loads(line)
            seen[(r['ver'], r['lang'], r['key'])] = r
    for (ver, lang, key), r in seen.items():
        if r['status'] != 200 or ver == 'sitemap':
            continue
        p = os.path.join(docscan, 'raw', site, ver, lang,
                         re.sub(r'[^A-Za-z0-9._-]', '_', key) + '.html.gz')
        if not os.path.exists(p):
            continue
        with gzip.open(p, 'rt', encoding='utf-8') as g:
            text = g.read()
        out[(ver, lang, key)] = (ad_extract if site == 'ad' else bx_extract)(text)
    return out


# --- a tiny s-expression reader for the measured cadtui table ------------
def sexp_read(s):
    s = re.sub(r';[^\n]*', '', s)
    toks = re.findall(r'"(?:[^"\\]|\\.)*"|[()]|[^\s()"]+', s)
    pos = 0

    def rd():
        nonlocal pos
        t = toks[pos]; pos += 1
        if t == '(':
            lst = []
            while toks[pos] != ')':
                if toks[pos] == '.':
                    pos += 1
                    tail = rd()
                    pos += 1
                    return (lst, tail)          # dotted pair
                lst.append(rd())
            pos += 1
            return lst
        if t.startswith('"'):
            return json_unescape(t[1:-1])
        return t
    return rd()


def load_measured():
    if not os.path.exists(MEASURED_FILE):
        return {}
    data = sexp_read(open(MEASURED_FILE, encoding='utf-8').read())
    out = {}
    for prod in data:
        product = prod[0].upper()
        for cmd in prod[1:]:
            pairs = []
            for pair in cmd[1:]:
                (intl,), local = pair
                pairs.append((intl, local))
            out[(product, cmd[0].upper())] = pairs
    return out


def inventory_options():
    s = open(INVENTORY, encoding='utf-8').read()
    out = {}
    for e in s.split('\n(:name ')[1:]:
        name = json_unescape(re.match(r'"((?:[^"\\]|\\.)*)"', e).group(1))
        m = re.search(r':options \((.*?)\)\n :arguments', e, re.S)
        if m:
            opts = [re.sub(r'\s*\(.*\)$', '', json_unescape(o)).lower()
                    for o in re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1))]
            out['_' + name.upper().lstrip('_')] = set(opts)
    return out


VALUE_PROMPT_END = re.compile(
    r'\b(name|names|factor|value|size|units|number|file|path|text|string|'
    r'height of \w+|length of \w+)$', re.I)


def is_keyword(label):
    """An English option heading that is a keyword, not a prompt: a word,
    or a short phrase (at most 3 words) that does not read as a question,
    a request or the name of a value to enter."""
    if not label or len(label) > 32 or len(label.split()) > 3:
        return False
    if any(c in label for c in '/<>?,.;:"') and label != '?':
        return False
    if len(label.split()) > 1 and (PROMPT_START.match(label)
                                   or VALUE_PROMPT_END.search(label)):
        return False
    return True


def build(docscan, only=None):
    measured = load_measured()
    table = {}   # locale -> product -> command -> version -> [(intl, local, src)]
    stats = {}
    for site, product, ref, locales, vnum in (
            ('ad', ':AUTOCAD', 'ENU', AD_LOCALES, int),
            ('bx', ':BRICSCAD', 'EN_US', BX_LOCALES, lambda v: int(v[1:]))):
        if not os.path.exists(os.path.join(docscan, site + '-status.jsonl')):
            continue
        pages = load_pages(docscan, site)
        seen_cmd = {}
        for (ver, lang, key), (title, items) in sorted(pages.items()):
            if lang != ref or (only and ver.lstrip('V') not in only):
                continue
            cmd = command_name(title)
            if not cmd or not items:
                continue
            # the same command reached by two keys (bx sitemap): keep one
            owner = seen_cmd.setdefault((ver, cmd), key)
            if owner != key:
                continue
            npos = sum(1 for i in items if i[0].startswith('pos:'))
            english = {}
            for iid, kind, label in items:
                label = intl_label(label)
                if is_keyword(label):
                    english.setdefault(iid, label)
            for lang2, locale in locales.items():
                lp = pages.get((ver, lang2, key))
                if not lp:
                    continue
                pairs, used = [], set()
                # id-less terms pair by position only when both pages
                # have the same number of them
                lpos = sum(1 for i in lp[1] if i[0].startswith('pos:'))
                for iid, kind, label in lp[1]:
                    if iid.startswith('pos:') and lpos != npos:
                        continue
                    intl = english.get(iid)
                    # identity pairs are the lookup's fallback: not stored
                    if intl and label and iid not in used \
                       and label.lower() != intl.lower() \
                       and (intl, label, ':DOCUMENTED') not in pairs:
                        used.add(iid)
                        pairs.append((intl, label, ':DOCUMENTED'))
                if pairs:
                    table.setdefault(locale, {}).setdefault(product, {}) \
                         .setdefault(cmd, {})[vnum(ver)] = pairs
                    stats[(site, ver, locale)] = stats.get((site, ver, locale), 0) + len(pairs)
    apply_measured(table, measured)
    for path in PAIRED_FILES:
        if os.path.exists(path):
            apply_paired(table, *load_paired(path))
    return table, stats


def load_paired(path):
    """(PRODUCT VERSION LOCALE {command: [(intl, local)]}) of a file written
    by scripts/optkw-probe-pair.py."""
    data = sexp_read(open(path, encoding='utf-8').read())
    product, version, locale = data[0].upper(), int(data[1]), data[2]
    commands = {}
    for cmd in data[3:]:
        commands[cmd[0].upper()] = [(i, l) for (i,), l in cmd[1:]]
    return product, version, locale, commands


def apply_paired(table, product, version, locale, commands):
    """Measured pairs win at VERSION. The row there starts from the row that
    applies to VERSION (its own, else the latest one below it), so the
    documented keywords the probe's first prompt does not show stay. A
    measured pair replaces the entry with the same local keyword or the same
    international one (either ignoring case, the international one first) --
    keeping that entry's international spelling, so a keyword keeps one
    international name across versions -- or is added."""
    for cmd, pairs in commands.items():
        versions = table.setdefault(locale, {}).setdefault(product, {}) \
                        .setdefault(cmd, {})
        before = {v: list(row) for v, row in versions.items()}
        below = [v for v in versions if v < version]
        if version not in versions:
            versions[version] = list(versions[max(below)]) if below else []
        row = versions[version]
        used = set()    # entries this measurement has set: two options may
        for intl, local in pairs:               # share one local word
            at = next((n for n, (i, l, s) in enumerate(row)
                       if n not in used and i.lower() == intl.lower()), None)
            if at is None:
                at = next((n for n, (i, l, s) in enumerate(row)
                           if n not in used and l.lower() == local.lower()), None)
            if at is None:
                row.append((intl, local, ':MEASURED'))
                at = len(row) - 1
            else:
                row[at] = (row[at][0], local, ':MEASURED')
            used.add(at)
            # As apply_measured: it holds at the later versions whose reference
            # writes that option as at VERSION.
            key = row[at][0].lower()

            def documented(v):
                return next((l for i, l, s in before.get(v, ())
                             if i.lower() == key), None)
            base = documented(version) if version in before else (
                documented(max(below)) if below else None)
            for v in versions:
                if v > version and base and documented(v) == base:
                    n = next(n for n, (i, l, s) in enumerate(versions[v])
                             if i.lower() == key)
                    if versions[v][n][2] == ':DOCUMENTED':
                        versions[v][n] = (versions[v][n][0], local, ':MEASURED')


def apply_measured(table, measured):
    """A measurement wins at its version, and at later versions while the
    documented local form of that option is the same as at the measured
    version (an undocumented / identity keyword counts as unchanged) or is
    the measured word itself, in other capitals."""
    locale = MEASURED['locale']
    for (product, cmd), pairs in measured.items():
        mver = MEASURED[product]
        versions = table.setdefault(locale, {}).setdefault(product, {}) \
                        .setdefault(cmd, {})
        docs = {v: {i.lower(): l for i, l, s in row if s == ':DOCUMENTED'}
                for v, row in versions.items()}
        for v in sorted(set(versions) | {mver}):
            if v < mver:
                continue
            row = versions.setdefault(v, [])
            for intl, local in pairs:
                k = intl.lower()
                doc = docs.get(v, {}).get(k)
                if v != mver and doc != docs.get(mver, {}).get(k) \
                   and (doc or '').lower() != local.lower():
                    continue
                idx = {i.lower(): n for n, (i, l, s) in enumerate(row)}
                if k in idx:
                    row[idx[k]] = (row[idx[k]][0], local, ':MEASURED')
                else:
                    row.append((intl, local, ':MEASURED'))


def q(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


def emit(table, out):
    lines = [
        ';;;; -*- mode:lisp; coding:utf-8 -*-',
        ';;;; option-keywords.sexp -- the command option keywords, per locale,',
        ';;;; product, command and product version: the international keyword',
        ';;;; a program passes to COMMAND / INITGET with a leading underscore,',
        ';;;; and the local keyword a user of that locale sees and types.',
        ';;;;',
        ';;;; Normative data of the AutoLISP / Visual LISP specification (chapter',
        ';;;; Commands, "Command option keywords"). GENERATED by',
        ';;;; scripts/docscan-extract.py from the vendors\' command references',
        ';;;; (help.autodesk.com, help.bricsys.com; scripts/docscan-harvest.py)',
        ';;;; and the measured prompts of',
        ';;;; ' + MEASURED_FILE,
        *(';;;; ' + f for f in PAIRED_FILES),
        ';;;; -- do not hand-edit, re-run the scripts.',
        ';;;;',
        ';;;; ((LOCALE (PRODUCT (COMMAND (VERSION (INTL LOCAL SOURCE) ...) ...) ...) ...) ...)',
        ';;;;   LOCALE  "fr_FR" ...; PRODUCT :AUTOCAD or :BRICSCAD;',
        ';;;;   COMMAND the international command name, "_OFFSET";',
        ';;;;   VERSION the product\'s dialect version (2022, 27), ascending; a',
        ';;;;           dialect version takes the entry of the greatest VERSION',
        ';;;;           not above it (the last one when none is asked); a',
        ';;;;           version whose entry equals the previous one is omitted;',
        ';;;;   INTL    the English keyword, as the English reference writes it;',
        ';;;;   LOCAL   the keyword in LOCALE;',
        ';;;;   SOURCE  :MEASURED (read off the product\'s own prompt: its capitals',
        ';;;;           are the abbreviation) or :DOCUMENTED (the reference\'s',
        ';;;;           option heading: the capitals are not the abbreviation).',
        ';;;; A :MEASURED entry wins over the documented one. A documented',
        ';;;; keyword whose local form is the international one is not listed:',
        ';;;; an absent keyword is its own local form.',
        '',
        '(']
    for locale in sorted(table):
        lines.append(' (' + q(locale))
        for product in sorted(table[locale]):
            lines.append('  (' + product)
            for cmd in sorted(table[locale][product]):
                versions = table[locale][product][cmd]
                lines.append('   (' + q(cmd))
                prev = None
                for v in sorted(versions):
                    row = versions[v]
                    if row == prev:
                        continue
                    prev = row
                    lines.append('    (%d' % v)
                    for intl, local, src in row:
                        lines.append('     (%s %s %s)' % (q(intl), q(local), src))
                    lines[-1] += ')'
                lines[-1] += ')'
            lines[-1] += ')'
        lines[-1] += ')'
    lines.append(')')
    with open(out, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines) + '\n')


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    docscan = args[0] if args else 'build/docscan'
    out = args[1] if len(args) > 1 else 'autolisp-spec/documentation/option-keywords.sexp'
    only = None
    for a in sys.argv[1:]:
        if a.startswith('--versions='):
            only = set(a.split('=', 1)[1].split(','))
    table, stats = build(docscan, only)
    emit(table, out)
    if '--stats' in sys.argv:
        for k in sorted(stats):
            print(*k, stats[k])
