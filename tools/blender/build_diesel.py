"""Flood room diesel set. Blender Z up, controls face -Y, valve faces -X."""
import sys
from pathlib import Path
from math import pi, cos, sin

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_props_kit import Builder, kit

OUT = kit.ROOT / "props" / "generator"
DARK, PAINT, METAL = "stove_enamel", "diesel_sage", "duct_galvanised"
RED, IVORY, GOLD = "vehicle_paint_red", "vehicle_paint_white", "vehicle_paint_yellow"
RUST = "iron_painted_rusty"


def save(b, name):
    obj = b.build(name if name == "Diesel" else name + "_Detail", kit.collection(name))
    kit.export_glb([obj], OUT / (name + ".glb"))


def enclosure():
    b = Builder()
    # Steel runners and bolted hold-downs
    for side in (-1, 1):
        y = side * .505
        b.soft((0,y,.079),(2.6,.167,.124),.009,RUST)
        for x in (-1.22,1.22):
            b.soft((x,y,.02),(.156,.19,.04),.006,METAL)
            b.cyl((x,y,.15),.029,.03,"z",METAL,6)
    b.soft((0,0,.19),(2.39,1.09,.126),.018,DARK)
    b.soft((0,0,.819),(2.345,1.026,1.18),.032,PAINT)
    b.soft((0,0,1.398),(2.396,1.092,.064),.014,PAINT)
    b.soft((0,0,1.355),(2.36,1.045,.017),.005,DARK)
    for side in (-1,1):
        for x, width in [(-.737,.727),(.38,1.445)]:
            b.soft((x,side*.515,.795),(width,.036,1.03),.016,DARK)
            b.soft((x,side*.528,.795),(width-.021,.035,1.008),.014,PAINT)
            for z in (.44,1.14):
                b.cyl((x-width/2+.013,side*.551,z),.013,.113,"z",METAL)
            b.soft((x+width/2-.082,side*.551,.788),(.076,.018,.137),.008,DARK)
            b.cyl((x+width/2-.082,side*.568,.79),.015,.079,"z",METAL)
        b.soft((-.79,side*.549,.86),(.51,.018,.691),.008,DARK)
        for i in range(14):
            b.soft((-.79,side*.561,.55+.048*i),(.49,.038,.022),.006,PAINT,2)
        # Recessed radiator at either end
        b.soft((side*1.17,0,.994),(.042,.895,.566),.014,DARK)
        for i in range(11):
            b.soft((side*1.188,0,.736+.048*i),(.042,.868,.024),.007,PAINT,2)
        for y in (-.41,.41):
            for z in (.335,1.314):
                b.cyl((side*1.18,y,z),.014,.025,"x",METAL,6)
    save(b,"Diesel")
    b = Builder()
    # Exhaust sleeve, silencer and bent outlet
    b.cyl((.9,.3,1.46),.127,.084,"z",DARK,32)
    b.cyl((.9,.3,1.77),.061,.65,"z",RUST,32)
    b.cyl((.9,.3,1.815),.116,.42,"z",METAL,32)
    for z in (1.62,1.991):
        b.cyl((.9,.3,z),.122,.033,"z",DARK,32)
    b.tube([(.9,.3,2.07),(.9,.3,2.19),(.92,.3,2.24),(.97,.3,2.26),(1.135,.3,2.26)],.058,RUST,24)
    b.cyl((1.136,.3,2.26),.051,.003,"x",DARK,24)
    # Exposed fuel line with unions
    b.tube([(-1.16,.29,.38),(-1.23,.29,.38),(-1.23,.24,.43),(-1.23,-.34,.43),(-1.23,-.39,.38),(-1.16,-.39,.38)],.021,RUST,16)
    for y in (-.3,-.1,.2):
        b.cyl((-1.23,y,.43),.032,.047,"y",METAL,6)
    b.cyl((-1.23,-.2,.46),.043,.114,"z",GOLD,8)
    b.cyl((-1.279,-.2,.5),.027,.116,"x",METAL)
    # Control cabinet, piano hinge, two analogue meters and selector
    b.soft((.4,-.575,.9),(.604,.093,.62),.019,DARK)
    b.soft((.4,-.623,.9),(.553,.017,.567),.008,"almirah_steel")
    for x in (.162,.638):
        for z in (.65,1.148):
            b.cyl((x,-.636,z),.008,.012,"y",METAL,6)
    for x in (.284,.516):
        b.cyl((x,-.64,1.04),.085,.032,"y",DARK,40)
        b.cyl((x,-.657,1.04),.073,.004,"y",IVORY,40)
        for i in range(13):
            a = -.53 + i*.35
            b.tube([(x+r*cos(a),-.661,1.04+r*sin(a)) for r in (.05,.065)],.002,DARK)
        b.cyl((x,-.664,1.04),.009,.006,"y",DARK)
    for i in range(6):
        b.cyl((.215+i*.074,-.646,.876),.016,.029,"y",DARK)
        b.cyl((.215+i*.074,-.661,.876),.011,.007,"y",RED if i<3 else GOLD)
    b.cyl((.4,-.641,.749),.074,.023,"y",GOLD,32)
    b.cyl((.4,-.662,.749),.054,.029,"y",DARK,32)
    for x in (.22,.58):
        b.soft((x,-.639,.74),(.092,.018,.072),.005,DARK)
        for i in range(3):
            b.soft((x,-.65,.723+.017*i),(.066,.005,.005),.001,METAL)
    save(b,"Fittings")


def controls():
    b = Builder()
    b.torus((0,0,0),.126,.014,"x",RED,40)
    for i in range(5):
        a = i*2*pi/5
        b.tube([(0,0,0),(0,.126*cos(a),.126*sin(a))],.011,RED)
    b.cyl((0,0,0),.033,.043,"x",RED)
    b.cyl((-.027,0,0),.019,.019,"x",METAL,6)
    save(b,"FuelWheel")
    b = Builder()
    b.soft((0,0,0),(.036,.052,.101),.008,RED)
    b.soft((0,-.027,.029),(.009,.004,.026),.001,IVORY)
    save(b,"Starter")
    b = Builder()
    b.tube([(0,0,0),(-.046,0,-.017)],.003,RED)
    save(b,"Needle")


def plinth():
    b = Builder()
    # A thin cap over the existing solid. The low tread stays submerged.
    b.soft((0,0,-.078),(4.839,4.039,.167),.018,"concrete_stained")
    for x in (-1.795,-.598,.598,1.795):
        for y in (-.998,.998):
            b.soft((x,y,-.014),(1.19,1.989,.048),.006,"concrete_floor_worn",2)
    for side in (-1,1):
        b.soft((0,side*1.9,.011),(4.66,.061,.004),.001,"kerb_paint_yellow")
        b.soft((side*2.30,0,.011),(.061,3.74,.004),.001,"kerb_paint_yellow")
        for x in (-1.48,0,1.48):
            y = side*1.49
            b.soft((x,y,.011),(1.472,.182,.008),.003,DARK)
            for j in range(32):
                b.soft((x+(j-15.5)*.045,y,.016),(.021,.162,.01),.003,METAL,1)
            for edge in (-1,1):
                b.soft((x,y+edge*.082,.017),(1.474,.02,.012),.002,RUST,1)
    save(b,"PlinthCap")


kit.reset_scene()
enclosure()
controls()
plinth()
