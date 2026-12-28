import textwrap,re
T="""*2.6.265*: *PRESSPULL.* From AutoCAD: a point inside of a bounded area makes a solid of the area, by a height or by a point; islands are left out, and the edges of solids in the plane of the UCS bound areas too. A point on a closed curve makes a solid of it, one on an open curve a surface. The curves and the solids that are there stay as they are; RETURN takes the last height, and Multiple takes several areas at once. On BricsCAD the name stays the alias of DMPUSHPULL. The properties Centroid, MomentOfInertia, ProductOfInertia, RadiiOfGyration, PrincipalMoments and PrincipalDirections of a solid are in the world under the AutoCAD dialects too when another UCS is current."""
NEW="PRESSPULL".split()
p='RELEASE_NOTES.org'; s=open(p,encoding='utf-8').read()
s=re.sub(r'\*2\.6\.265\*: \*.*?\n\n','',s,flags=re.S)
m='For the chronology and the issue-by-issue'
assert s.count(m)==1
s=s.replace(m,textwrap.fill(T,132,break_long_words=False,break_on_hyphens=False)+'\n\n'+m)
open(p,'w',encoding='utf-8').write(s)
p='clautolisp/documentation/clautolisp-host-interface-spec.org'; s=open(p,encoding='utf-8').read()
N=433+len(NEW)
s=s.replace('*As built* (clautolisp 2.6.264','*As built* (clautolisp 2.6.265').replace('the engine runs 433 commands','the engine runs %d commands'%N)
i=s.index('-ARRAY, -ATTDEF') if '-ARRAY, -ATTDEF' in s else s.index('-ARRAY, -ATTACH'); j=re.compile(r'ZPERPENDICULAR,\s+ZVERTEX').search(s,i).end()
L=[x.strip() for x in re.sub(r'\s+',' ',s[i:j]).split(',')]
for w in NEW:
    if w not in L: L.insert(next(q for q,y in enumerate(L) if y>w),w) if any(y>w for y in L) else L.append(w)
print(len(L), N, s.count('the engine runs %d'%N), s.count('(clautolisp 2.6.265'))
s=s[:i]+textwrap.fill(', '.join(L),104,break_long_words=False,break_on_hyphens=False)+s[j:]
open(p,'w',encoding='utf-8').write(s)
p='autolisp-spec/documentation/autolisp-visual-lisp-specification-draft.org'; s=open(p,encoding='utf-8').read()
s=s.replace('#+VERSION: 0.14.111\n','#+VERSION: 0.14.112\n'); open(p,'w',encoding='utf-8').write(s)

p='issues/open/deferred-more-commands.issue'; s=open(p,encoding='utf-8').read()
if '2.6.265' not in s:
    s=s.rstrip('\n')+"""
- PRESSPULL (AutoCAD) is done in 2.6.265 (=probes/sunset/probe-presspull.lsp=: AutoCAD 2022); what is left is in
  =deferred-solid-leftovers=.
"""
    open(p,'w',encoding='utf-8').write(s)
p='issues/open/deferred-solid-leftovers.issue'; s=open(p,encoding='utf-8').read()
o='- =PRESSPULL= (=IMPRINT= is done in 2.6.250).\n'
if '2.6.265' not in s:
    assert s.count(o)==1
    s=s.replace(o,"""- =PRESSPULL= is done in 2.6.265 for areas and curves (=cador/source/command-presspull.lisp=, =probes/sunset/probe-presspull.lsp=, AutoCAD
  2022; =IMPRINT= in 2.6.250). Not done: sides of solids, which AutoCAD refuses too when the point comes from =COMMAND=, so that this could
  not be measured; areas that a part of a spline bounds. Not followed: AutoCAD refuses by =COMMAND= every point in a plan view, and in one
  that leans the points on circles and lines, in rings, and at some other places, by what is on the screen; here they are taken.
- The numbers of mass of a solid are in the world on AutoCAD 2022 and BricsCAD V25 whatever the UCS is
  (=probes/sunset/probe-mass-properties-in-ucs.lsp=; V27 did not start that day). Not followed: on V25 =vlax-property-available-p= says no
  for Perimeter, Centroid and the moments of a region, which =vlax-get-property= gives.
""")
    open(p,'w',encoding='utf-8').write(s)
p='issues/open/TRIAGE.org'; s=open(p,encoding='utf-8').read()
for m,t in (('| deferred-more-commands | parity | DEFERRED | ','2.6.265, mesure le 2026-12-28 (AutoCAD 2022) : PRESSPULL. '),('| deferred-solid-leftovers | DEFERRED (P4) | ','2.6.265, mesure le 2026-12-28 : PRESSPULL des zones et des courbes ; restent les faces de solides et les splines. ')):
    assert s.count(m)==1
    if m+'2.6.265' not in s: s=s.replace(m,m+t)
open(p,'w',encoding='utf-8').write(s)
