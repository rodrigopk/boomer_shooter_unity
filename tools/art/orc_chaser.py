"""Generator for the orc chaser billboard (128x128, DawnBringer 32, ADR-0028).

Builds the approved idle pose from z-ordered shapes, then applies bevel shading
(light from the top-left), occlusion shadows, interior part lines and an
exterior outline, and writes an RGBA PNG. Feet sit on row 126.

Regenerate the asset (from the repo root):

    python3 -I tools/art/orc_chaser.py boomer-shooter-game/assets/textures/enemies/orc_chaser.png
    aseprite -b boomer-shooter-game/assets/textures/enemies/orc_chaser.png \
        --palette boomer-shooter-game/assets/palettes/dawnbringer_32.gpl \
        --color-mode indexed \
        --save-as boomer-shooter-game/assets/textures/enemies/orc_chaser.aseprite

The .aseprite file is the editable source; hand edits there win over this
script (re-running it overwrites them). Pass a pose name after the output path to render a draft attack frame.
"""
import math, os, struct, sys, zlib

W = H = 128
OUT = sys.argv[1]
PALETTE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                       "boomer-shooter-game", "assets", "palettes", "dawnbringer_32.gpl")

C = {
    "outline": (34, 32, 52),
    "sk_hi": (153, 229, 80), "sk": (106, 190, 48), "sk_sh": (75, 105, 47), "sk_dk": (50, 60, 57),
    "met_hi": (203, 219, 252), "met": (155, 173, 183), "met_sh": (132, 126, 135), "met_dk": (89, 86, 82),
    "bone_hi": (238, 195, 154), "bone": (217, 160, 102), "bone_sh": (143, 86, 59),
    "red_hi": (217, 87, 99), "red": (172, 50, 50), "red_sh": (69, 40, 60),
    "lea_hi": (143, 86, 59), "lea": (102, 57, 49), "lea_sh": (69, 40, 60),
    "pant_hi": (138, 111, 48), "pant": (82, 75, 36), "pant_sh": (50, 60, 57),
    "brass": (251, 242, 54), "brass_sh": (138, 111, 48),
    "eye": (251, 242, 54), "black": (34, 32, 52),
}


def _load_palette(path):
    """Returns the set of RGB tuples in a GIMP .gpl palette file."""
    colours = set()
    with open(path) as f:
        for line in f:
            parts = line.split()
            if len(parts) >= 3 and all(p.isdigit() for p in parts[:3]):
                colours.add(tuple(int(p) for p in parts[:3]))
    return colours


_off_palette = {k: v for k, v in C.items() if v not in _load_palette(PALETTE)}
if _off_palette:
    sys.exit("colours not in DawnBringer 32: %s" % _off_palette)

RAMPS = {
    "skin": ("sk_hi", "sk", "sk_sh"),
    "snout": ("sk_hi", "sk_hi", "sk"),
    "metal": ("met_hi", "met", "met_dk"),
    "bone": ("bone_hi", "bone", "bone_sh"),
    "red": ("red_hi", "red", "red_sh"),
    "leather": ("lea_hi", "lea", "lea_sh"),
    "pants": ("pant_hi", "pant", "pant_sh"),
    "blade": ("met_hi", "met", "met_sh"),
    "wood": ("bone_sh", "lea", "lea_sh"),
}

# ---- shape helpers -------------------------------------------------------
def ellipse(cx, cy, rx, ry):
    return lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0

def capsule(ax, ay, bx, by, r0, r1=None):
    r1 = r0 if r1 is None else r1
    def f(x, y):
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
        px, py = ax + dx * t, ay + dy * t
        return math.hypot(x - px, y - py) <= r0 + (r1 - r0) * t
    return f

def bezier_tube(p0, p1, p2, r0, r1, steps=40):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        pts.append((x, y, r0 + (r1 - r0) * t))
    return lambda x, y: any(math.hypot(x - px, y - py) <= r for px, py, r in pts)

def poly(points):
    def f(x, y):
        inside = False
        n = len(points)
        for i in range(n):
            x1, y1 = points[i]; x2, y2 = points[(i + 1) % n]
            if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
                inside = not inside
        return inside
    return f

def union(*fs):
    return lambda x, y: any(f(x, y) for f in fs)

# ---- the figure ----------------------------------------------------------
# The chop swings toward the camera. The haft projects shorter as it points
# forward, and the camera sees the top of the head and the edge below it.
POSES = {
    # Haft ends, left and right elbows, and upper-body displacement.
    "ready": ((30, 118), (110, 34), (37, 84), (99, 74), (0, 0)),
    "windup_start": ((37, 102), (98, 29), (34, 79), (99, 66), (0, 2)),
    "windup_lift": ((45, 84), (83, 24), (33, 70), (98, 56), (0, 5)),
    "windup_coil": ((55, 68), (67, 16), (35, 61), (94, 52), (0, 9)),
    "raise": ((55, 61), (67, 11), (35, 52), (92, 45), (0, 0)),
    "strike": ((54, 51), (69, 69), (36, 70), (90, 68), (0, 6)),
    "follow_through": ((53, 63), (66, 103), (36, 83), (89, 81), (0, 13)),
}
pose = sys.argv[2] if len(sys.argv) > 2 else "ready"
HA, HB, LE, RE, lean = POSES[pose]
crouch = lean[1] if pose.startswith("windup_") else 0
def on_haft(t):
    return (HA[0] + (HB[0] - HA[0]) * t, HA[1] + (HB[1] - HA[1]) * t)
# In the forward poses, draw the hands close together along the projected
# shaft. Their slight lateral offset lets both grips read at game scale.
LF, RF = on_haft(0.29), on_haft(0.74)
if pose in ("strike", "follow_through"):
    LF = (LF[0] - 3, LF[1])
    RF = (RF[0] + 3, RF[1])

hd = (HB[0] - HA[0], HB[1] - HA[1]); hl = math.hypot(*hd)
U = (hd[0] / hl, hd[1] / hl)          # along haft
def shift(shape, dx, dy):
    return lambda x, y: shape(x - dx, y - dy)


def blade_coordinates(x, y):
    dx, dy = x - HB[0], y - HB[1]
    return dx * U[0] + dy * U[1] + 7, dx * U[1] - dy * U[0]


def blade_shape(x, y):
    u, v = blade_coordinates(x, y)
    if v < 1.5 or v > 21:
        return False
    half = 4 + v * 0.6                # flares outward
    return abs(u) <= half and v <= 21 - u ** 2 / 45.0


def blade_back(x, y):                 # small spike on the other side
    u, v = blade_coordinates(x, y)
    v = -v
    return 1 <= v <= 8 and abs(u) <= 3.6 - v * 0.42


def frontal_blade():
    # In this view the broad cheeks overlap. A narrow top face catches the
    # light, and the silhouette tapers to the cutting bit below the socket.
    width = {"windup_coil": 5, "raise": 5, "strike": 8, "follow_through": 6}[pose]
    length = 13 if pose == "strike" else 16
    x, y = HB
    shoulder = poly([(x - width, y), (x + width, y), (x + width, y + 5),
                     (x + 2, y + length - 3), (x + 1, y + length),
                     (x - 2, y + length), (x - 3, y + length - 3),
                     (x - width, y + 7)])
    top = poly([(x - width, y), (x - width + 1, y - 5),
                (x + width - 1, y - 5), (x + width, y)])
    return [
        ("blade", "metal", 22, shoulder, True),
        ("blade_top", "blade", 23, top, True),
    ]


# (name, ramp, z, shape, structural)
parts = [
    ("leg_l", "pants", 1, capsule(55, 100, 53, 114, 6.5), True),
    ("leg_r", "pants", 1, capsule(73, 100, 75, 114, 6.5), True),
    ("boot_l", "leather", 2, union(ellipse(51, 120, 9, 6), capsule(53, 112, 53, 118, 6.5)), True),
    ("boot_r", "leather", 2, union(ellipse(77, 120, 9, 6), capsule(75, 112, 75, 118, 6.5)), True),
    ("skirt", "red", 3, poly([(45, 90), (83, 90), (88, 106), (80, 103), (74, 107), (66, 103),
                              (59, 107), (52, 103), (40, 106)]), True),
    ("torso", "red", 4, union(ellipse(64, 80, 23, 18), ellipse(64, 72, 26, 10)), True),
    ("belt", "leather", 6, poly([(42, 88), (86, 88), (86, 94), (42, 94)]), True),
    ("buckle", "metal", 7, poly([(60, 87), (68, 87), (68, 95), (60, 95)]), True),
    ("arm_l_up", "skin", 8, capsule(43 + lean[0], 68 + lean[1], *LE, 7, 6), True),
    ("arm_l_lo", "skin", 9, capsule(*LE, *LF, 6, 5.5), True),
    ("bracer_l", "leather", 10, capsule(*(LE[i] + (LF[i] - LE[i]) * 0.3 for i in range(2)),
                                        *(LE[i] + (LF[i] - LE[i]) * 0.7 for i in range(2)), 5.5)
     if pose != "ready" else capsule(41, 88, 46, 92, 5.5), True),
    ("haft", "wood", 11 if pose == "ready" else 19, capsule(*HA, *on_haft(0.74), 2.2), True),
    # upper haft + blade sit in front of the ear/head so the axe is ready to strike
    ("haft_top", "wood", 19, capsule(*on_haft(0.74), HB[0] + U[0] * 3, HB[1] + U[1] * 3, 2.2), True),
    ("fist_l", "skin", 13 if pose == "ready" else 21, ellipse(LF[0], LF[1], 6, 5.5), True),
    ("arm_r_up", "skin", 8, capsule(85 + lean[0], 68 + lean[1], *RE, 7, 6), True),
    ("arm_r_lo", "skin", 9, capsule(*RE, *RF, 5.5, 5), True),
    ("pauldron", "metal", 12, lambda x, y: ellipse(43, 68, 10, 7)(x, y) and y <= 70, True),
    ("fist_r", "skin", 21, ellipse(RF[0], RF[1], 6, 5.5), True),
    ("ear_l", "skin", 14, poly([(48, 42), (31, 33), (40, 48), (49, 50)]), True),
    ("ear_r", "skin", 14, poly([(80, 42), (97, 33), (88, 48), (79, 50)]), True),
    ("head", "skin", 15, union(ellipse(64, 46, 17, 15), ellipse(64, 54, 19, 9)), True),
    ("snout", "snout", 16, ellipse(64, 52, 6.5, 4.8), True),
    ("horn_l", "bone", 17, bezier_tube((47, 33), (32, 32), (33, 14), 3.6, 0.8), True),
    ("horn_r", "bone", 17, bezier_tube((81, 33), (96, 32), (95, 14), 3.6, 0.8), True),
    ("helmet", "metal", 18, union(lambda x, y: ellipse(64, 38, 20, 14)(x, y) and y <= 36,
                                  poly([(43, 34), (85, 34), (85, 39), (43, 39)])), True),
]

if pose in ("ready", "windup_start", "windup_lift"):
    parts.append(("blade", "blade", 20, union(blade_shape, blade_back), True))
else:
    parts.extend(frontal_blade())

zbuf = [[None] * W for _ in range(H)]
for name, ramp, z, shape, structural in parts:
    if name in ("torso", "pauldron") or 14 <= z <= 18:
        shape = shift(shape, *lean)
    if crouch and name in ("skirt", "belt", "buckle"):
        shape = shift(shape, 0, crouch)
    for y in range(H):
        for x in range(W):
            if shape(x + 0.5, y + 0.5):
                cur = zbuf[y][x]
                if cur is None or cur[2] <= z:
                    zbuf[y][x] = (name, ramp, z, structural)

def part_at(x, y):
    if 0 <= x < W and 0 <= y < H:
        return zbuf[y][x]
    return None

img = [[None] * W for _ in range(H)]
for y in range(H):
    for x in range(W):
        p = zbuf[y][x]
        if p is None:
            continue
        name, ramp, z, _ = p
        hi, base, sh = RAMPS[ramp]
        col = base
        same = lambda dx, dy: (part_at(x + dx, y + dy) or (None,))[0] == name
        # bevel: shadow on bottom-right edge, highlight on top-left edge
        if not same(2, 2) or not same(3, 1) or not same(0, 3):
            col = sh
        elif not same(-1, -1) or not same(-2, 0) or not same(0, -2):
            col = hi
        # occlusion: something in front just above/left casts a shadow
        for dx, dy in ((0, -1), (0, -2), (-1, -1)):
            q = part_at(x + dx, y + dy)
            if q is not None and q[2] > z and q[0] != name:
                col = sh
        img[y][x] = C[col]

# interior part lines: back part gets a dark line where a front part touches it
for y in range(H):
    for x in range(W):
        p = zbuf[y][x]
        if p is None:
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = part_at(x + dx, y + dy)
            if q is not None and q[2] > p[2] and q[1] != p[1] or (q is not None and q[2] > p[2] and q[0].split("_")[0] != p[0].split("_")[0] and p[1] == q[1]):
                img[y][x] = C["outline"]
                break

def put(x, y, c):
    if pose != "ready" and y < 70:
        x += lean[0]
        y += lean[1]
        if zbuf[y][x][2] > 18:
            return
    img[y][x] = C[c]

# ---- face details --------------------------------------------------------
for ex in (56, 72):                      # eyes: 4x3 yellow, dark pupil toward centre
    for dx in range(-2, 2):
        for dy in (44, 45, 46):
            put(ex + dx + (0 if ex < 64 else 1), dy, "eye")
    px = ex + (1 if ex < 64 else -1) + (0 if ex < 64 else 1) - (1 if ex < 64 else 0)
    put(px, 45, "black"); put(px, 46, "black")
    put(ex - 2 + (0 if ex < 64 else 1), 46, "sk_sh"); put(ex + 1 + (0 if ex < 64 else 1), 46, "sk_sh")
for i in range(6):                       # angry brows slanting down to the nose
    put(52 + i, 41 + i // 2, "black"); put(77 - i, 41 + i // 2, "black")
for nx in (61, 66):                      # nostrils: 2x2 dark holes
    for dx in (0, 1):
        for dy in (51, 52):
            put(nx + dx, dy, "black")
for x in range(55, 74):                  # mouth line with an underbite curve
    put(x, 59 + (1 if 58 <= x <= 70 else 0), "black")
for tx in (56, 71):                      # tusks pointing up out of the jaw
    for ty in range(55, 59):
        put(tx, ty, "bone_hi"); put(tx + 1, ty, "bone")
    put(tx, 54, "bone_hi")
    put(tx - 1, 57, "outline"); put(tx + 2, 57, "outline"); put(tx - 1, 56, "outline"); put(tx + 2, 56, "outline")
for rx in (47, 55, 64, 73, 81):          # helmet rivets on the brim
    put(rx, 36, "met_hi")
for ry in range(25, 34):                 # helmet centre ridge
    put(64, ry, "met_hi"); put(65, ry, "met_dk")
for y in range(90, 93):
    put(64, y + crouch, "black")

# ---- exterior outline ------------------------------------------------------
out = [row[:] for row in img]
for y in range(H):
    for x in range(W):
        if img[y][x] is not None:
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            xx, yy = x + dx, y + dy
            if 0 <= xx < W and 0 <= yy < H and img[yy][xx] is not None:
                out[y][x] = C["outline"]
                break

# ---- write PNG -------------------------------------------------------------
raw = b"".join(b"\x00" + b"".join(bytes((*px, 255)) if px else b"\x00\x00\x00\x00" for px in row) for row in out)
def chunk(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
with open(OUT, "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
bbox = [(x, y) for y in range(H) for x in range(W) if out[y][x]]
print("bbox x", min(p[0] for p in bbox), max(p[0] for p in bbox), "y", min(p[1] for p in bbox), max(p[1] for p in bbox))
