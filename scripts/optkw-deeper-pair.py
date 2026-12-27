#!/usr/bin/env python3
"""optkw-deeper-pair.py -- option keywords from EVERY prompt of the option
probes (defunq-alias-optkw-probe.lsp, optkw-deeper-prompts-probe.lsp).

  optkw-deeper-pair.py bricscad EN-RESULTS LOCAL-RESULTS VERSION LOCALE -o OUT
      Pairs an English and a localised install prompt by prompt, option by
      option: both runs type the same inputs, so the prompts correspond.

  optkw-deeper-pair.py autocad TABLE LOCAL-RESULTS... VERSION LOCALE -o OUT
      No English install: each option read off the localised prompts is
      matched, case and accents apart, with the local keywords TABLE
      (option-keywords.sexp) documents for that command, which gives its
      international keyword. What matches nothing, or two keywords, is listed
      in the header and left out.

OUT has the shape scripts/docscan-extract.py reads as a measurement.
"""
import argparse
import importlib.util
import os
import re
import sys
import unicodedata

HERE = os.path.dirname(os.path.abspath(__file__))


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, path))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


pair = load('optkw_probe_pair', 'optkw-probe-pair.py')
docscan = load('docscan_extract', 'docscan-extract.py')


def lines(path):
    return open(path, 'rb').read().decode('cp1252', 'replace').splitlines()


def bricscad_commands(path):
    """[(command, [log line ...])]: the logs of all the BEGIN blocks joined."""
    out = []
    for line in lines(path):
        if not line.startswith('LOG\t'):
            continue
        text = line[4:].rstrip()
        m = re.match(r'^: (_\S+)$', text)
        if m:
            out.append((m.group(1), []))
        elif out and text and not text.startswith('-----'):
            out[-1][1].append(text)
    return out


def autocad_commands(path):
    """[(command, log text)], a prompt wrapped over two lines rejoined."""
    out = []
    for line in lines(path):
        if line.startswith('BEGIN\t'):
            out.append((re.search(r'(_[^" )]+)', line).group(1), []))
        elif line.startswith('LOG\t') and out and not line.startswith('LOG\t[ AutoCAD -'):
            out[-1][1].append(line[4:].rstrip())
    return [(c, ' '.join(ls)) for c, ls in out]


def groups(text):
    return [pair.split_options(g)
            for g in re.findall(r'\[((?:[^\[\]]|\([^)]*\))*)\]', text)]


def plain(s):
    s = unicodedata.normalize('NFD', s.lower())
    return ' '.join(''.join(c for c in s if not unicodedata.combining(c)).split())


def bricscad(english, local):
    pairs, notes = {}, []
    en, lo = bricscad_commands(english), bricscad_commands(local)
    if [c for c, _ in en] != [c for c, _ in lo]:
        sys.exit('the two runs did not run the same commands')
    for (cmd, ep), (_, lp) in zip(en, lo):
        eo, lo_ = groups(' '.join(ep)), groups(' '.join(lp))
        if [len(o) for o in eo] != [len(o) for o in lo_]:
            notes.append(cmd)
            continue
        for a, b in zip(eo, lo_):
            for intl, loc in zip(a, b):
                pairs.setdefault(cmd, {}).setdefault(intl, loc)
    return pairs, notes


def documented(table, version, locale):
    """{command: [(intl, local)]} of TABLE for AutoCAD VERSION and LOCALE."""
    tree = docscan.sexp_read(open(table, encoding='utf-8').read())
    out = {}
    for loc in tree:
        if loc[0] != locale:
            continue
        for product in loc[1:]:
            if str(product[0]).upper() != ':AUTOCAD':
                continue
            for command in product[1:]:
                rows = sorted(command[1:], key=lambda r: int(r[0]))
                best = [r for r in rows if int(r[0]) <= version] or rows[:1]
                out[command[0]] = [(e[0], e[1]) for e in best[-1][1:]]
    return out


def autocad(table, results, version, locale):
    known, pairs, notes = documented(table, version, locale), {}, []
    for path in results:
        for cmd, text in autocad_commands(path):
            for option in (o for g in groups(text) for o in g):
                found = {i for i, l in known.get(cmd, []) if plain(l) == plain(option)}
                if len(found) == 1:
                    pairs.setdefault(cmd, {}).setdefault(found.pop(), option)
                elif f'{cmd} {option}' not in notes:
                    notes.append(f'{cmd} {option}')
    return pairs, notes


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('product', choices=('bricscad', 'autocad'))
    ap.add_argument('files', nargs='+')
    ap.add_argument('--version', type=int, required=True)
    ap.add_argument('--locale', required=True)
    ap.add_argument('-o', '--output', required=True)
    a = ap.parse_args()
    if a.product == 'bricscad':
        pairs, notes = bricscad(*a.files)
        how = 'an English and a localised install, paired prompt by prompt.'
    else:
        pairs, notes = autocad(a.files[0], a.files[1:], a.version, a.locale)
        how = "a localised install's prompts, matched with the documented keywords."
    out = [';;;; -*- mode:lisp; coding:utf-8 -*-',
           ';;;; GENERATED by scripts/optkw-deeper-pair.py -- do not hand-edit.',
           f';;;; {a.product} {a.version} {a.locale}: option keywords MEASURED on',
           f';;;; {how} (INTERNATIONAL . LOCAL).']
    out += [f';;;; not used: {n}' for n in notes]
    out.append(f'(:{a.product.upper()} {a.version} {pair.q(a.locale)}')
    for cmd in sorted(pairs):
        out.append(f' ({pair.q(cmd)}')
        out += [f'  ({pair.q(i)} . {pair.q(l)})' for i, l in pairs[cmd].items()]
        out[-1] += ')'
    out[-1] += ')'
    open(a.output, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
    print(f'{a.output}: {len(pairs)} commands, {sum(map(len, pairs.values()))} pairs,'
          f' {len(notes)} not used')


if __name__ == '__main__':
    main()
