"""Compact delivery van, metres, nose +X. Rendered in rain, parked and unlit."""
import sys
from pathlib import Path
from math import sin, cos, pi
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_props_kit import Builder, kit, boxed
from vehicle_parts import tyre, spine

kit.reset_scene()
b = Builder()
body, seal, glass = "vehicle_paint_white", "vehicle_black_matte", "glass_vehicle"
steel, alloy = "chrome", "engine_alloy"
amber, red, lens = "lamp_indicator_amber", "lamp_tail_red", "lamp_off_glass"


def panel(at, size, r, mat=body, tilt=0):
    start = len(b.bm.verts)
    b.soft(at, size, r, mat, 4)
    if tilt:
        rotation = Matrix.Rotation(tilt, 3, "Y")
        centre = Vector(at)
        for v in b.bm.verts[start:]:
            v.co = centre + rotation @ (v.co - centre)


# Pressed panels and the rounded roof, inset glasshouse with a raked screen.
panel((0,0,.82),(3.35,1.46,.474),.091)
panel((0,0,.408),(3.22,1.14,.39),.07,seal)
panel((-.16,0,1.383),(2.94,1.408,.814),.1)
panel((-.16,0,1.78),(2.95,1.428,.079),.038)
for y in (-.45,-.23,0,.23,.45):
    panel((-.23,y,1.818),(2.4,.036,.019),.009)
spine(b, [(1.21,0,1.368,.69,.366,.356,12),
          (1.29,0,1.37,.689,.355,.36,12),
          (1.44,0,1.192,.688,.16,.187,9),
          (1.529,0,1.061,.658,.041,.055,6)], body, count=48)
panel((1.422,0,1.382),(.071,1.328,.668),.035,seal,-.372)
panel((1.434,0,1.388),(.059,1.278,.619),.029,glass,-.372)
for y in (-.31,.31):
    b.tube([(1.582,y+.135,1.032),(1.558,y-.023,1.11),(1.552,y-.224,1.119)],.009,seal)
    b.tube([(1.557,y-.25,1.121),(1.557,y+.244,1.107)],.012,seal)
panel((-1.63,0,1.38),(.05,1.295,.59),.024,seal)
panel((-1.65,0,1.38),(.021,1.23,.536),.01,glass)
panel((-1.674,0,.88),(.03,.196,.055),.014,seal)
panel((-1.662,0,1.717),(.027,.306,.042),.012,red)
for s in (-1,1):
    panel((.01,s*.674,.389),(1.61,.104,.422),.038)
    for x in (-1.532,1.532):
        panel((x,s*.642,.429),(.251,.159,.376),.046)
    for x in (-1.12,1.12):
        c = (x,s*.629,.283)
        tyre(b,c,.283,.056,.085)
        b.cyl((x,s*.72,.283),.177,.042,"y",alloy,40)
        b.torus((x,s*.743,.283),.159,.011,"y",steel,40)
        for i in range(12):
            a = pi*i/6
            b.cyl((x+.127*cos(a),s*.742,.283+.127*sin(a)),.021,.007,"y",seal,12)
            if i%3 == 0:
                b.cyl((x+.063*cos(a),s*.752,.283+.063*sin(a)),.014,.026,"y",steel,6)
        b.cyl((x,s*.749,.283),.049,.043,"y",alloy,24)
        b.cyl((x,s*.582,.283),.317,.062,"y",seal,40)
        b.tube([(x+.323*cos(i*pi/32),s*.713,.281+.323*sin(i*pi/32)) for i in range(33)],.021,body)
        panel((x-.307,s*.651,.218),(.023,.16,.219),.011,seal)
    for x,w in [(-1.11,.824),(-.175,.936),(.811,.884)]:
        panel((x,s*.699,1.386),(w,.052,.562),.025,seal)
        panel((x,s*.718,1.386),(w-.055,.021,.503),.01,glass)
    for x in (-.694,.326,1.294):
        panel((x,s*.73,.82),(.008,.007,.421),.003,seal)
    for x in (.163,.515):
        panel((x,s*.731,.933),(.182,.021,.054),.009,seal)
        panel((x,s*.748,.938),(.149,.021,.023),.009,alloy)
    panel((-.99,s*.732,.899),(1.089,.012,.035),.005,alloy)
    panel((0,s*.732,.669),(3.081,.021,.045),.009,seal)
    panel((.027,s*.729,.246),(1.52,.015,.036),.007,alloy)
    b.tube([(1.184,s*.691,1.114),(1.22,s*.79,1.127),(1.21,s*.834,1.16)],.023,seal)
    panel((1.21,s*.834,1.218),(.09,.18,.189),.044,seal)
    panel((1.164,s*.834,1.22),(.012,.145,.143),.005,steel)
    panel((1.671,s*.493,.817),(.079,.382,.202),.039,seal)
    panel((1.696,s*.456,.823),(.063,.277,.149),.031,lens)
    for i in range(9):
        panel((1.728,s*(.36+.024*i),.82),(.006,.006,.103),.002,steel)
    panel((1.695,s*.632,.823),(.057,.07,.145),.025,amber)
    for i,mat in enumerate((red,lens,red,amber)):
        panel((-1.669,s*.607,.668+.088*i),(.061,.124,.086),.026,mat)
    panel((s*1.636,0,.439),(.148,1.452,.318),.069,seal)
    panel((s*1.718,0,.487),(.021,.355,.185),.01,"vehicle_paint_yellow")
    for y in (-.128,.128):
        b.cyl((s*1.731,y,.551),.008,.008,"x",steel,8)
panel((1.673,0,.814),(.038,.595,.19),.017,seal)
for i in range(4):
    panel((1.695,0,.737+.047*i),(.017,.578,.013),.006,alloy)
panel((1.707,0,.829),(.019,.074,.054),.009,steel)
for y in (-.37,.37):
    for i in range(3):
        panel((1.712,y,.383+i*.045),(.018,.306,.019),.009,alloy)

coll = kit.collection("Matsubara")
kit.export_glb(boxed("KeiVan",[b.build("KeiVan",coll)],coll),
               kit.ROOT / "props/decor/matsubara/KeiVan.glb")


# Detachable cycle fittings, local to the existing bicycle and its falling hull.
b = Builder()
for x in (-.55,.55):
    for i in range(16):
        a = (i+.5)*pi/8
        side = .03 if i%2 else -.03
        b.tube([(x+.018*cos(a+.49),side,.33+.018*sin(a+.49)),
                (x+.286*cos(a),0,.33+.286*sin(a))],.0014,steel,4)
    panel((x+.187,0,.418),(.064,.012,.021),.005,amber)
for i in range(1,4):
    h = .74 + i*.06
    b.tube([(.42,-.17,h),(.74,-.17,h),(.74,.17,h),(.42,.17,h),(.42,-.17,h)],.0026,steel,5)
for side in (-1,1):
    for i in range(4):
        x = .46+.08*i
        b.tube([(x,side*.17,.74),(x,side*.17,.98)],.0022,steel,5)
    b.tube([(.18,side*.215,.965),(.22,side*.234,.961),(.187,side*.283,.946)],.005,alloy)
    b.tube([(.192,side*.22,.959),(.284,side*.116,.858),(.341,side*.078,.707),
            (.463,side*.044,.662)],.004,seal)
    b.tube([(-.328,side*.07,.745),(-.648,side*.036,.753),(-.751,-side*.07,.744)],.006,seal)
panel((-.794,0,.717),(.023,.099,.046),.01,seal)
panel((-.81,0,.718),(.01,.081,.034),.004,red)
b.cyl((.738,0,.788),.042,.066,"x",alloy,24)
b.cyl((.772,0,.788),.036,.009,"x",lens,24)
b.torus((.775,0,.788),.038,.004,"x",steel,24)
kit.export_glb([b.build("CycleKit_Detail",coll)], kit.ROOT / "props/decor/matsubara/CycleKit.glb")
