"""The ornaments, drawn by rule: Shared/Ornaments.swift for the iPhone, and vector drawables for Android (python3 tools/ornaments.py [android res folder]).
A corner piece stands in the upper right corner of a box of 100 by 100 and, turned half round, in the lower left one. A band repeats along the foot."""
import math, os, sys
from math import sin, cos, pi, radians as rad
H = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
f = lambda v: ('%.1f' % v).rstrip('0').rstrip('.').replace('-0', '0') if abs(v) < 0.05 else ('%.1f' % v).rstrip('0').rstrip('.')
P = lambda *p: ' '.join(f(x) for q in p for x in q)
def poly(l, close=True): return 'M' + P(l[0]) + 'L' + P(*l[1:]) + ('Z' if close else '')
def on(c, r, a): return (c[0] + r * cos(rad(a)), c[1] + r * sin(rad(a)))
def circle(c, r):
    k = 0.5523 * r; x, y = c
    return f'M{P((x+r,y))}C{P((x+r,y+k),(x+k,y+r),(x,y+r))}C{P((x-k,y+r),(x-r,y+k),(x-r,y))}C{P((x-r,y-k),(x-k,y-r),(x,y-r))}C{P((x+k,y-r),(x+r,y-k),(x+r,y))}Z'
def sparkle(c, r, n=4, waist=0.16):
    s = 'M' + P(on(c, r, -90))
    for i in range(n):
        a, b = -90 + 360 / n * i, -90 + 360 / n * (i + 1); s += 'C' + P(on(c, r * waist * 1.6, a + 8), on(c, r * waist * 1.6, b - 8), on(c, r, b))
    return s + 'Z'
def crescent(c, r, tilt=-35, d=0.52, q=0.83):
    a = math.degrees(math.acos((1 + d * d - q * q) / (2 * d))); o = [on(c, r, tilt + a + (360 - 2 * a) * i / 40) for i in range(41)]
    e = on(c, d * r, tilt); s = math.degrees(math.atan2(o[-1][1] - e[1], o[-1][0] - e[0])); z = math.degrees(math.atan2(o[0][1] - e[1], o[0][0] - e[0]))
    while z > s: z -= 360
    return poly(o + [on(e, q * r, s + (z - s) * i / 36) for i in range(1, 36)])
def leaf(p, a, l, w=0.36):
    e = on(p, l, a); return f'M{P(p)}C{P(on(p, l*0.45, a-w*90), on(p, l*0.85, a-w*40), e)}C{P(on(p, l*0.85, a+w*40), on(p, l*0.45, a+w*90), p)}Z'
def flower(c, r, n=5, turn=0):
    s = ''
    for i in range(n):
        a = turn + 360 / n * i; e = on(c, r, a); s += f'M{P(on(c, r*0.24, a))}C{P(on(c, r*0.75, a-44), on(c, r*1.16, a-26), e)}C{P(on(c, r*1.16, a+26), on(c, r*0.75, a+44), on(c, r*0.24, a))}Z'
    return s + circle(c, r * 0.15)
def curl(p, a, r, turns=1.35, side=1, n=26):
    """A tendril that leaves p in the direction a and rolls up."""
    l = [p]; x, y = p; h = a
    for i in range(n): t = i / n; k = 1 - 0.80 * t; step = r * k * 2 * pi * turns / n; h += side * 360 * turns / n; x += step * cos(rad(h)); y += step * sin(rad(h)); l.append((x, y))
    return l
def smooth(l):
    s = 'M' + P(l[0])
    for i in range(len(l) - 1):
        a, b, c, d = l[max(0, i - 1)], l[i], l[i + 1], l[min(len(l) - 1, i + 2)]
        s += 'C' + P((b[0] + (c[0] - a[0]) / 6, b[1] + (c[1] - a[1]) / 6), (c[0] - (d[0] - b[0]) / 6, c[1] - (d[1] - b[1]) / 6), c)
    return s
def bezier(a, b, c, d, n=12): return [tuple((1-t)**3*a[i] + 3*(1-t)**2*t*b[i] + 3*(1-t)*t*t*c[i] + t**3*d[i] for i in (0, 1)) for t in [k / n for k in range(n + 1)]]

def moon(): return crescent((70, 32), 21) + sparkle((84, 24), 7, 5, 0.34) + sparkle((40, 14), 3.4) + sparkle((90, 66), 3) + sparkle((55, 66), 2.4), ''
def stars():
    l = [(88, 12, 8), (68, 9, 4), (93, 33, 5), (76, 27, 6.5), (55, 20, 5), (40, 7, 3.2), (86, 52, 3.6), (66, 43, 3.6), (94, 70, 2.8), (47, 35, 2.4), (24, 13, 2.2), (78, 64, 2)]
    return ''.join(sparkle((x, y), r) for x, y, r in l) + ''.join(circle(c, 0.9) for c in [(80, 6), (60, 31), (97, 46), (50, 9), (72, 55), (33, 22), (90, 84)]), ''
def star8(c, r):
    q = r * cos(pi / 4) / cos(pi / 8 - pi / 8) ; inner = r * cos(rad(45)) / cos(rad(22.5)); return poly([on(c, r if i % 2 == 0 else inner, 22.5 * i) for i in range(16)])
def geometric():
    r = 12.5; s = ''; t = ''
    for i in range(5):
        for j in range(5):
            if i + j <= 4 - (1 if i == j == 2 else 0): c = (100 - i * 2 * r, j * 2 * r); s += star8(c, r); t += star8(c, r * 0.42) if i + j < 4 else ''
    return t, s
def flowers():
    v = bezier((101, 74), (92, 48), (72, 48), (74, 26)) ; w = bezier((74, 26), (75, 8), (50, 22), (26, -1))
    st = smooth(v + w[1:]); fl = ''
    for (p, a, r, side, tn) in [((94.5, 58), -150, 5.2, 1, 1.25), ((81, 44), -20, 4.6, -1, 1.2), ((71, 15), -170, 4.4, -1, 1.2), ((52, 12), 95, 5, 1, 1.25), ((40, 7.5), -100, 0.1, 1, .2), ((98, 68), 175, 4, -1, 1.2)]:
        if r > 1: st += smooth(curl(p, a, r, tn, side))
    fl += flower((88, 14), 11.5, 5, 12) + flower((93, 38), 6.4, 5, 40) + flower((62, 27), 5.6, 5, 0) + flower((36, 13), 4.4, 5, 20) + flower((84, 62), 4.4, 5, 60)
    for p, a, l in [((90, 51), -60, 10), ((78, 38), 168, 10), ((74, 22), 30, 7), ((61, 13.5), -70, 9), ((45, 10), 140, 9), ((97, 65), -130, 8), ((30, 2.5), 100, 8), ((66, 14), 60, 7), ((99, 78), 165, 9), ((99.5, 72), -70, 8)]: fl += leaf(p, a, l)
    return fl, st
def lantern(x, y, s):
    q = lambda a, b: (x + a * s, y + b * s); t = f'M{P((x, 0))}L{P(q(0, -9))}' + circle(q(0, -7.6), 1.4 * s)
    b = f'M{P(q(-3,-4.5))}C{P(q(-3,-6.6),q(3,-6.6),q(3,-4.5))}L{P(q(5.4,-1.5))}L{P(q(-5.4,-1.5))}Z' + f'M{P(q(-4.4,12.2))}L{P(q(4.4,12.2))}L{P(q(3,15))}L{P(q(-3,15))}Z' + circle(q(0, 17), 1.2 * s)
    t += f'M{P(q(-5,-0.6))}C{P(q(-8.6,3.6),q(-7.4,8.6),q(-4,11.4))}L{P(q(4,11.4))}C{P(q(7.4,8.6),q(8.6,3.6),q(5,-0.6))}Z' + f'M{P(q(0,-0.6))}L{P(q(0,11.4))}M{P(q(-2.4,-0.6))}C{P(q(-4.2,3.6),q(-3.8,8.6),q(-2,11.4))}M{P(q(2.4,-0.6))}C{P(q(4.2,3.6),q(3.8,8.6),q(2,11.4))}'
    return b, t
def lanterns():
    a = [lantern(87, 34, 1.5), lantern(63, 20, 1.05), lantern(43, 11, 0.7)]
    return ''.join(x[0] for x in a) + sparkle((74, 52), 3) + sparkle((52, 40), 2.2) + sparkle((97, 72), 2.4), ''.join(x[1] for x in a)
def arch(c, w, h, y=100):
    """A pointed arch that stands on y."""
    l, r = c - w / 2, c + w / 2; s = y - h * 0.55; return f'M{P((l, y))}L{P((l, s))}C{P((l, s - h*0.22), (c - w*0.10, y - h*0.86), (c, y - h))}C{P((c + w*0.10, y - h*0.86), (r, s - h*0.22), (r, s))}L{P((r, y))}'
# BANDS, 60 wide and as high as they say; they join at both ends
def arches(): return circle((30, 21.5), 1.5) + circle((0, 21.5), 1.5) + circle((60, 21.5), 1.5) + 'M0 40.6L60 40.6L60 42L0 42Z', ''.join(arch(30, w, h, 40) + arch(0, w, h, 40) + arch(60, w, h, 40) for w, h in ((27, 38), (20, 29), (13, 20)))
def sadu():
    s = ''
    for i in range(4):
        x = i * 15; s += poly([(x, 10), (x + 7.5, 2), (x + 15, 10), (x + 11, 10), (x + 7.5, 6.2), (x + 4, 10)]) + poly([(x + 5.6, 10), (x + 7.5, 8), (x + 9.4, 10)])
        s += poly([(x + 7.5, 13), (x + 13.5, 19), (x + 7.5, 25), (x + 1.5, 19)]) + poly([(x + 7.5, 16.4), (x + 4.9, 19), (x + 7.5, 21.6), (x + 10.1, 19)]) + poly([(x, 14), (x + 2.6, 16.6), (x, 19 - 0.0), (x, 14)]) + poly([(x + 15, 14), (x + 12.4, 16.6), (x + 15, 19), (x + 15, 14)])
        s += poly([(x, 28), (x + 7.5, 36), (x + 15, 28), (x + 11, 28), (x + 7.5, 31.8), (x + 4, 28)]) + poly([(x + 5.6, 28), (x + 7.5, 30), (x + 9.4, 28)])
    return s + 'M0 11.1L60 11.1L60 11.9L0 11.9ZM0 26.1L60 26.1L60 26.9L0 26.9ZM0 37.4L60 37.4L60 38.6L0 38.6Z', ''
def waves():
    s = ''
    for j, (a, w) in enumerate([(5, 0), (4.4, 0.25), (3.8, 0.5), (3.2, 0.75)]): s += smooth([(x, 9 + j * 7.4 + a * sin(2 * pi * (x / 60 + w))) for x in range(0, 61, 4)])
    return '', s
def palm(x, y, h, lean, s):
    top = (x + lean, y - h); m = (x + lean * 0.2, y - h * 0.5); w = 1.7 * s
    b = f'M{P((x - w, y))}C{P((x - w*0.8 + lean*0.05, y - h*0.4), (top[0] - w, y - h*0.75), (top[0] - w*0.5, top[1]))}L{P((top[0] + w*0.5, top[1]))}C{P((top[0] + w*0.3, y - h*0.75), (x + w*0.9 + lean*0.05, y - h*0.4), (x + w*1.2, y))}Z'
    for a, l in [(-168, 15), (-142, 16.5), (-115, 15), (-88, 13.5), (-62, 15), (-36, 16.5), (-10, 15), (18, 12), (162, 12)]:
        l *= s; e = (top[0] + l * cos(rad(a)), top[1] + l * sin(rad(a)) + l * 0.42); q = (top[0] + l * 0.55 * cos(rad(a)), top[1] + l * 0.75 * sin(rad(a)) - l * 0.10); d = 0.20 * l
        b += f'M{P(top)}C{P(q, (q[0] + (e[0]-q[0])*0.5, q[1] + (e[1]-q[1])*0.2), e)}C{P((q[0] + (e[0]-q[0])*0.35, q[1] + (e[1]-q[1])*0.35 + d), (q[0]*0.6 + top[0]*0.4, q[1]*0.6 + top[1]*0.4 + d*0.9), top)}Z'
    return b + circle((top[0] - 1.6 * s, top[1] + 1.6 * s), 1.2 * s) + circle((top[0] + 1.6 * s, top[1] + 1.8 * s), 1.2 * s)
def palms():
    dune = 'M0 100C16 92 38 92 56 96C72 99 86 90 100 92L100 100L0 100Z'
    return palm(80, 95, 52, -5, 1.25) + palm(58, 96, 33, 5, 0.9) + palm(94, 93, 36, 3, 0.85) + dune, ''
ALL = [  # name in the code, name on the screen, kind, box, drawing
    ('moon', 'هلال', 'top', (100, 100), moon), ('stars', 'نجوم', 'corner', (100, 100), stars), ('geometric', 'هندسي', 'corner', (100, 100), geometric), ('flowers', 'ورود', 'corner', (100, 100), flowers),
    ('lanterns', 'فوانيس', 'top', (100, 100), lanterns), ('palms', 'نخيل', 'foot', (100, 100), palms), ('arches', 'أقواس', 'band', (60, 42), arches), ('sadu', 'سدو', 'band', (60, 40), sadu), ('waves', 'أمواج', 'band', (60, 40), waves)]
if __name__ == '__main__' and not (len(sys.argv) > 1 and sys.argv[1] == 'look'):
    rows = []
    for n, ar, kind, (w, h), d in ALL: a, b = d(); rows.append(f'        Ornament(name: "{ar}", kind: .{kind}, w: {w}, h: {h}, fill: "{a}", line: "{b}")')
    open(H + '/Shared/Ornaments.swift', 'w', encoding='utf8').write('/// Written by tools/ornaments.py: every ornament is drawn by rule, in a box of its own.\nextension Ornament {\n    static let all: [Ornament] = [\n' + ',\n'.join(rows) + '\n    ]\n}\n')
    print(sum(map(len, rows)), 'characters')
