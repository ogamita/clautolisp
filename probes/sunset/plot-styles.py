"""Make the plot style tables that plot-styles-1.scr to -4.scr use, in the directory given.

The scripts were run on 2026-12-25 in the core console of AutoCAD 2022, with (setq okw-result-file "DIR/results.txt") put
before them, on a new drawing. The tables are not installed: AutoCAD takes one by its whole name. What was seen:
  color_policy 0, 4 and 5 give the colour of the table; 1, 6 and 7 that of the entity; 2 and 3 grey; screen mixes with white;
  lineweight n is the line n-1 of custom_lineweight_table; end_style 0 butt, 1 square, 2 round, 3 diamond; join_style 0 miter,
  1 bevel, 2 round; an adaptive pattern is there a whole number of times, with half a dash at both ends;
  linepattern_size has no effect; scale_factor has one on the line patterns, when apply_factor is TRUE;
  what has a true colour is not changed.
"""
import struct, sys, zlib

D = sys.argv[1]
def argb(r,g,b,m=0xC3): return struct.unpack('>i',bytes([m,r,g,b]))[0]
W=[0.0,0.05,0.09,0.1,0.13,0.15,0.18,0.2,0.25,0.3,0.35,0.4,0.45,0.5,0.53,0.6,0.65,0.7,0.8,0.9,1.0,1.06,1.2,1.4,1.58,2.0,2.11]
S={2:dict(color=argb(255,0,0),mode_color=argb(255,0,0),color_policy=5),3:dict(screen=50),4:dict(color_policy=3),5:dict(lineweight=14),6:dict(lineweight=21),
 7:dict(linetype=1),8:dict(linetype=0),9:dict(fill_style=66),10:dict(end_style=0),11:dict(end_style=2),12:dict(color_policy=3,screen=50),
 13:dict(color=argb(0,0,255),mode_color=argb(0,0,255),color_policy=5,screen=30),14:dict(color=argb(0,0,255),mode_color=argb(0,0,255),color_policy=3),
 15:dict(linetype=2),16:dict(linetype=3),17:dict(linetype=1,adaptive_linetype='FALSE'),18:dict(fill_style=72),19:dict(lineweight=1),
 20:dict(color=argb(200,100,50),mode_color=argb(200,100,50),color_policy=7),21:dict(linetype=28),22:dict(screen=0),23:dict(physical_pen_number=5,virtual_pen_number=5),24:dict(fill_style=64),25:dict(lineweight=2)}
def table(styles,scale=1.0,apply='FALSE'):
    t='description="\naci_table_available=TRUE\nscale_factor=%s\napply_factor=%s\ncustom_lineweight_display_units=0\naci_table{\n'%(scale,apply)
    t+=''.join(' %d="Color_%d\n'%(i,i+1) for i in range(255))+'}\nplot_style{\n'
    for i in range(255):
        s=dict(color=-1,color_policy=1,physical_pen_number=0,virtual_pen_number=0,screen=100,linepattern_size=0.5,linetype=31,adaptive_linetype='TRUE',lineweight=0,fill_style=73,end_style=4,join_style=5)
        o=styles.get(i+1,{}); r=[]
        for k,v in s.items():
            r.append((k,o.get(k,v)))
            if k=='color' and 'mode_color' in o: r.append(('mode_color',o['mode_color']))
        t+=' %d{\n  name="Color_%d\n  localized_name="Color_%d\n  description="\n'%(i,i+1,i+1)+''.join('  %s=%s\n'%x for x in r)+' }\n'
    t+='}\ncustom_lineweight_table{\n'+''.join(' %d=%s\n'%x for x in enumerate(W))+'}\n\0'
    d=t.encode('latin1'); z=zlib.compress(d)
    return b'PIAFILEVERSION_2.0,CTBVER1,compress\r\npmzlibcodec'+struct.pack('<III',zlib.adler32(z),len(d),len(z))+z
X=argb(200,100,50)
L={i:dict(linetype=i,adaptive_linetype='FALSE') for i in range(1,31)}; LA={i:dict(linetype=i) for i in range(1,31)}
M={}
for p in range(8): M[1+p]=dict(color=X,mode_color=X,color_policy=p); M[9+p]=dict(color_policy=p)
for e in range(4): M[17+e]=dict(end_style=e,lineweight=26); M[21+e]=dict(join_style=e,end_style=0,lineweight=26)
for f in range(9): M[30+f]=dict(fill_style=64+f)
M[40]=dict(linetype=1,adaptive_linetype='FALSE',linepattern_size=1.0); M[41]=dict(linetype=1,adaptive_linetype='FALSE',linepattern_size=0.25); M[42]=dict(linetype=1)
M[43]=dict(linetype=3,lineweight=26); M[44]=dict(fill_style=65,linepattern_size=1.0); M[45]=dict(linetype=1,end_style=0,lineweight=26)
for n,t in (('mine',table(S)),('scaled',table(S,2.0,'TRUE')),('l',table(L)),('a',table(LA)),('m',table(M)),('s',table(L,2.0,'TRUE'))):
    open(D+'/'+n+'.ctb','wb').write(t)
