#!/usr/bin/env python3
"""The DXF files of probe-code-pages.lsp, and what a CAD made of them.

    make-code-page-files.py make BASE-2000.dxf BASE-R12.dxf DIR   write DIR/NAME.dxf for every page
    make-code-page-files.py read DIR                              the texts of DIR/w-NAME-{10,04,12}.dxf

The bases are drawings that AutoCAD saved in these versions (samples of the
products are not in this repository). Each file gets a TEXT for every sixteen
bytes from 128 on, a word of a page of two bytes, and the escapes \\U+XXXX and
\\M+NXXXX. In the console of AutoCAD 2022, on NAME.dxf:

    _.DXFOUT w-NAME-10.dxf _V 2010 16
    _.DXFOUT w-NAME-04.dxf _V 2004 16
    _.DXFOUT w-NAME-12.dxf _V R12 16
"""
import os
import re
import sys

WORDS = {'932': '日本語ソ能', '936': '中文汉字', '949': '한국어', '950': '中文漢字功'}
PAGES = (['ANSI_874', 'ANSI_932', 'ANSI_936', 'ANSI_949', 'ANSI_950'] + ['ANSI_125%d' % i for i in range(9)]
         + ['ansi_1251', 'DOS437', 'DOS850', 'DOS852', 'DOS866', 'DOS932', 'ISO8859-1', 'UTF-8', '', 'FOO',
            'ISO8859-5', '8859_5', 'MACINTOSH', 'MAC-ROMAN', 'BIG5', 'GB2312', 'KSC5601', 'JOHAB',
            'ANSI_1361', 'DOS855', 'DOS857', 'DOS864', 'DOS949', 'ASCII'])
OLD = ['ANSI_1251', 'ansi_932', 'dos850', 'dos437', '', 'ANSI_1252']


def name(page, r12):
    if page == 'ansi_1251' and not r12:
        return 'nlow1251'
    return ('o' if r12 else 'n') + (re.sub('[^a-z0-9]', '', page.lower()) or 'none')


def texts(page, r12, owner):
    number = re.sub(r'\D', '', page)
    lines = [b'R%X ' % first + bytes(range(first, first + 16)) for first in range(0x80, 0x100, 16)]
    if number in WORDS:
        lines = [b'W ' + WORDS[number].encode('cp' + number)]
    lines += [rb'U \U+0416\U+20AC\U+65E5', rb'M \M+193FA\M+2D6D0\M+3A4A4\M+4B0A1\M+5B0A1', b'E x\xe9\xdf']
    out = b''
    for i, line in enumerate(lines):
        groups = [(0, b'TEXT'), (5, b'FFA%X' % i)]
        if not r12:
            groups += [(330, owner), (100, b'AcDbEntity')]
        groups += [(8, b'0')] + ([] if r12 else [(100, b'AcDbText')])
        groups += [(10, b'0.0'), (20, b'%d.0' % (2 * i)), (30, b'0.0'), (40, b'1.0'), (1, line)]
        if not r12:
            groups += [(100, b'AcDbText')]
        out += b''.join(b'%3d\r\n%s\r\n' % group for group in groups)
    return out


def make(base, page, r12):
    data = open(base, 'rb').read()
    line = b'  9\r\n$DWGCODEPAGE\r\n  3\r\n'
    data = re.sub(re.escape(line) + rb'[^\r]*\r\n', b'', data)
    if page:
        data = re.sub(rb'(\$ACADVER\r\n +1\r\n[^\r]*\r\n)', lambda m: m[1] + line + page.encode() + b'\r\n', data, count=1)
    data = re.sub(rb'(\$HANDSEED\r\n +5\r\n)[^\r]*', rb'\g<1>FFFF', data)
    owner = None if r12 else re.search(rb'BLOCK_RECORD\r\n +5\r\n([0-9A-F]+)\r\n(?:(?!BLOCK_RECORD).)*?\*Model_Space',
                                       data, re.S)[1]
    at = data.index(b'\r\nENTITIES\r\n') + len(b'\r\nENTITIES\r\n')
    return data[:at] + texts(page, r12, owner) + data[at:]


def read(path):
    lines = open(path, 'rb').read().replace(b'\r\n', b'\n').split(b'\n')
    page, kind, found, last = None, None, [], None
    for code, value in zip(lines[0::2], lines[1::2]):
        code = code.strip()
        if last == b'$DWGCODEPAGE':
            page = value.decode()
        if code == b'0':
            kind = value
        if code == b'1' and kind == b'TEXT' and re.match(rb'R[0-9A-F]0 |[WUME] ', value):
            found.append(value)
        last = value
    return page, found


def main():
    if sys.argv[1] == 'make':
        for r12, pages in ((False, PAGES), (True, OLD)):
            for page in pages:
                with open(os.path.join(sys.argv[4], name(page, r12) + '.dxf'), 'wb') as file:
                    file.write(make(sys.argv[3 if r12 else 2], page, r12))
    else:
        names = sorted({f[2:-7] for f in os.listdir(sys.argv[2]) if re.match(r'w-.*-(10|04|12)\.dxf$', f)})
        for n in names:
            for version in ('10', '04', '12'):
                path = os.path.join(sys.argv[2], 'w-%s-%s.dxf' % (n, version))
                if not os.path.exists(path):
                    continue
                page, found = read(path)
                print('%s saved as %s, page %s' % (n, {'10': '2010', '04': '2004', '12': 'R12'}[version], page))
                for text in found:
                    print('   ', ascii(text.decode('utf-8')) if version == '10' else ascii(text)[1:])


main()
