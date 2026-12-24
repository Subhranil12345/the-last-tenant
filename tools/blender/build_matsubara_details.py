"""Reusable visual fixtures in metres. Run with Blender in background mode."""
import sys
from pathlib import Path
from math import sin, cos, pi, sqrt
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_props_kit import Builder, kit

OUT = kit.ROOT / "props" / "decor" / "matsubara"
IRON, STEEL = "stove_enamel", "duct_galvanised"
BLACK = "vehicle_black_matte"


def export(name, obj):
    coll = kit.collection("Matsubara")
    kit.export_glb([obj.build(name + "_Detail", coll)], OUT / (name + ".glb"))


def guard(pendant):
    b = Builder()
    if pendant:
        b.lathe((0,0,0), [(0,.061),(.128,.061),(.166,.034),(.17,.039),(.095,.11),
                (.056,.121),(.05,.157),(.022,.165),(0,.165)], IRON, 48)
        b.torus((0,0,.04),.167,.005,"z",STEEL,48)
        b.cyl((0,0,.17),.019,.035,"z",STEEL,24)
        b.cyl((0,0,.052),.041,.035,"z",BLACK,24)
    else:
        b.lathe((0,0,0),[(0,-.17),(.078,-.17),(.082,-.16),(.078,-.15),(.076,-.08),
               (.067,-.064),(0,-.064)],IRON,40)
        b.torus((0,0,-.147),.077,.004,"z",STEEL,32)
        b.cyl((0,0,.08),.078,.026,"z",IRON,32)
        b.cyl((0,0,.1),.046,.016,"z",STEEL,32)
        b.cyl((0,-.077,-.111),.016,.015,"y","brass_worn",20)
        b.tube([(.087*cos(pi*i/24),0,.069+.133*sin(pi*i/24)) for i in range(25)],.004,STEEL)
    for i in range(8):
        a = pi*i/4
        b.tube([(cos(a)*r,sin(a)*r,z) for r,z in [(.067,.069),(.074,.033),(.074,-.046),
                (.061,-.068),(.037,-.076),(.003,-.076)]],.0032,IRON)
    for z in [-.05,.013,.057]:
        b.torus((0,0,z),.073,.003,"z",STEEL,32)
    export("PendantGuard" if pendant else "BatteryGuard", b)


def slipper():
    b = Builder()
    def net(points, mat, loop=False):
        rings = [[b.bm.verts.new(v) for v in row] for row in points]
        for a,c in zip(rings,rings[1:]):
            for j in range(0 if loop else 1,len(a)):
                f=b.bm.faces.new((a[j-1],a[j],c[j],c[j-1]))
                f.smooth=True
                b._tag([f],mat)
        if loop:
            for row in [rings[0],rings[-1]]:
                b._tag([b.bm.faces.new(row)],mat)
    def outline(a, r, z):
        return (.052*r*sin(a)*(1+.13*cos(a)), -.134*r*cos(a), z+.006*max(0,cos(a))**6)
    net([[outline(pi*j/24,r,z) for j in range(48)] for r,z in
        [(.93,.001),(1,.004),(1,.012),(.95,.016)]],"cloth_leather",True)
    net([[outline(pi*j/24,r,z) for j in range(48)] for r,z in
        [(.95,.015),(.96,.019),(.89,.023)]],"cloth_linen",True)
    # Curved padded upper, with a turned inner lining and bound opening.
    def arch(t,a,h):
        w=.053*(1-.14*t)*sqrt(max(.001,1-(1-t)**4))
        return (w*cos(a),-.132+.138*t+.013*sin(a)*t,.017+h*sin(a)*sqrt(t)*(1.34-.46*t))
    net([[arch(i/24,pi*j/24,h) for j in range(25)] for h,n in
         [(.071,range(24,-1,-1)),(.064,range(25))] for i in n],"cloth_denim")
    b.tube([arch(1,pi*j/24,.068) for j in range(25)],.0036,"cloth_linen")
    b.tube([arch(.83,pi*j/24,.071) for j in range(25)],.0012,"cloth_linen")
    b.tube([outline(pi*j/24,.97,.016) for j in range(49)],.0017,"cloth_linen")
    export("HouseSlipper", b)


def crow():
    plumage = "crow_feathers"
    b = Builder()
    for side in [-1,1]:
        x=side*.031
        b.tube([(x,0,.003),(x,.017,.071),(x,-.023,.132)],.006,BLACK)
        for j in [-1,0,1]:
            b.tube([(x,.023,.002),(x,0,.006),(x+j*.016,-.031,.003),(x+j*.019,-.036,-.005)],.003,BLACK,6)
    b.blob((0,.015,.15),.083,plumage,(.9,1.56,1.04))
    b.blob((0,-.066,.197),.071,plumage,(.86,1,1.28))
    for i in range(-3,4):
        b.tube([(i*.008,.082,.158),(i*.012,.197,.14),(i*.015,.302-.005*abs(i),.115)],.013,plumage,8,(0,0,1),(.29,1))
    for side in [-1,1]:
        for j in range(7):
            b.tube([(side*.05,-.046,.19),(side*.067,.042,.206-.012*j),
                    (side*.036,.24-.012*j,.15-.009*j)],.017,plumage,8,(1,0,0),(.58,1))
    export("Crow", b)
    b=Builder()
    b.blob((0,0,0),.055,plumage,(.94,1.2,1.05))
    b.cyl((0,-.084,.001),.002,.091,"y",BLACK,16,radius_top=.023)
    b.tube([(0,-.054,.017),(0,-.088,.013),(0,-.116,.003),(0,-.13,-.006)],.006,BLACK)
    for side in [-1,1]:
        b.blob((side*.042,-.03,.008),.008,"steel_stainless")
    export("CrowHead", b)


kit.reset_scene()
OUT.mkdir(exist_ok=True, parents=True)
guard(True)
guard(False)
slipper()
crow()
