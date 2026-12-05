"""Port Python dari chiisa_coil/helix.rb + sweep.rb untuk memeriksa
matematika dan mesh sebelum dijalankan di SketchUp.

Bukan pengganti uji di SketchUp: ini hanya memastikan rumus dan winding
mesh benar (ruby.exe tidak terpasang di mesin ini).

Jalankan: python _test/port_check.py
"""
import math

TAU = 2.0 * math.pi

# ----------------------------------------------------------------- helix


def point(dm, pitch, t, hand=1):
    r = 0.5 * dm
    a = hand * TAU * t
    return (r * math.cos(a), r * math.sin(a), pitch * t)


def turns_from_height(height, pitch):
    if pitch is None or pitch <= 0.0:
        return 0.0
    return height / pitch


def wire_length(dm, pitch, turns):
    r = 0.5 * dm
    return math.hypot(turns * pitch, TAU * r * turns)


def pitch_angle_deg(dm, pitch):
    r = 0.5 * dm
    return math.atan2(pitch, TAU * r) * 180.0 / math.pi


def curvature_radius(dm, pitch):
    r = 0.5 * dm
    c = pitch / TAU
    return (r * r + c * c) / r


def steps(turns, seg):
    n = int(round(turns * seg))
    return max(1, n)


def polyline(dm, pitch, turns, seg, hand=1):
    n = steps(turns, seg)
    return [point(dm, pitch, (turns * i) / n, hand) for i in range(n + 1)]

# ----------------------------------------------------------------- sweep


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def vlen(v):
    return math.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2)


def normalize(v):
    l = vlen(v)
    if l < 1e-12:
        return (0.0, 0.0, 0.0)
    return (v[0] / l, v[1] / l, v[2] / l)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1],
            a[2] * b[0] - a[0] * b[2],
            a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def perpendicular(t):
    ax, ay, az = abs(t[0]), abs(t[1]), abs(t[2])
    if ay <= ax and ay <= az:
        a = (0.0, 1.0, 0.0)
    elif ax <= az:
        a = (1.0, 0.0, 0.0)
    else:
        a = (0.0, 0.0, 1.0)
    return normalize(cross(t, a))


def tangents(points):
    n = len(points)
    out = []
    for i in range(n):
        if i == 0:
            d = sub(points[1], points[0])
        elif i == n - 1:
            d = sub(points[i], points[i - 1])
        else:
            d = sub(points[i + 1], points[i - 1])
        out.append(normalize(d))
    return out


def frames(ts):
    n = len(ts)
    t0 = ts[0]
    n0 = perpendicular(t0)
    out = [(n0, cross(t0, n0))]
    for i in range(1, n):
        t = ts[i]
        prev = out[i - 1][0]
        d = dot(prev, t)
        v = (prev[0] - t[0] * d, prev[1] - t[1] * d, prev[2] - t[2] * d)
        l = vlen(v)
        v = perpendicular(t) if l < 1e-9 else (v[0] / l, v[1] / l, v[2] / l)
        out.append((v, cross(t, v)))
    return out


def build(points, radius, wseg):
    n = len(points)
    assert n >= 2 and wseg >= 3 and radius > 0
    ts = tangents(points)
    fs = frames(ts)
    verts = []
    rings = []
    for i in range(n):
        c = points[i]
        nn, bb = fs[i]
        ring = []
        for k in range(wseg):
            a = TAU * k / wseg
            ca = math.cos(a) * radius
            sa = math.sin(a) * radius
            ring.append(len(verts))
            verts.append((c[0] + nn[0] * ca + bb[0] * sa,
                          c[1] + nn[1] * ca + bb[1] * sa,
                          c[2] + nn[2] * ca + bb[2] * sa))
        rings.append(ring)

    polys = []
    for i in range(n - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(wseg):
            k2 = (k + 1) % wseg
            polys.append((a[k], a[k2], b[k2], b[k]))
    return verts, polys, rings


def caps(rings):
    return [tuple(reversed(rings[0])), tuple(rings[-1])]


def signed_volume(verts, polys):
    vol = 0.0
    for p in polys:
        a = verts[p[0]]
        for i in range(1, len(p) - 1):
            b = verts[p[i]]
            c = verts[p[i + 1]]
            vol += dot(a, cross(b, c)) / 6.0
    return vol


def closed(polys):
    count = {}
    for p in polys:
        for i in range(len(p)):
            a, b = p[i], p[(i + 1) % len(p)]
            key = (a, b) if a < b else (b, a)
            count[key] = count.get(key, 0) + 1
    return all(v == 2 for v in count.values())

# ----------------------------------------------------------------- test


results = []


def cek(name, ok, detail=""):
    results.append((name, ok, detail))


def main():
    dm, pitch, turns, wire = 20.0, 5.0, 10.0, 3.0
    seg, wseg = 24, 12
    r = dm / 2
    h = turns * pitch

    cek("H = N.p", abs(h - 50.0) < 1e-12, "%.2f mm" % h)

    exp_l = math.sqrt(h * h + (TAU * r * turns) ** 2)
    got_l = wire_length(dm, pitch, turns)
    cek("panjang kawat", abs(got_l - exp_l) < 1e-9,
        "%.3f mm (ref %.3f)" % (got_l, exp_l))
    cek("panjang kawat vs 2.pi.R.N", got_l > TAU * r * turns,
        "%.2f > %.2f" % (got_l, TAU * r * turns))

    exp_a = math.atan2(pitch, TAU * r) * 180 / math.pi
    cek("sudut pitch", abs(pitch_angle_deg(dm, pitch) - exp_a) < 1e-9,
        "%.3f deg" % exp_a)

    c = pitch / TAU
    exp_rc = (r * r + c * c) / r
    cek("radius kelengkungan", abs(curvature_radius(dm, pitch) - exp_rc) < 1e-12,
        "%.4f mm (kawat r = %.2f)" % (exp_rc, wire / 2))

    pts = polyline(dm, pitch, turns, seg)
    n = steps(turns, seg)
    cek("jumlah titik", len(pts) == n + 1, "%d titik" % len(pts))
    cek("ujung z = H", abs(pts[-1][2] - h) < 1e-9, "%.3f" % pts[-1][2])
    cek("ujung balik ke sudut 0",
        abs(pts[-1][0] - r) < 1e-9 and abs(pts[-1][1]) < 1e-9,
        "x %.3f y %.3f" % (pts[-1][0], pts[-1][1]))
    cek("titik awal di (R,0,0)",
        abs(pts[0][0] - r) < 1e-12 and abs(pts[0][2]) < 1e-12, "")

    ptsl = polyline(dm, pitch, turns, seg, -1)
    cek("putar kiri = cermin", abs(ptsl[1][1] + pts[1][1]) < 1e-12,
        "y %.4f vs %.4f" % (ptsl[1][1], pts[1][1]))

    # --- mesh ---
    verts, body, rings = build(pts, wire / 2, wseg)
    allp = body + caps(rings)
    cek("jumlah ring", len(rings) == len(pts), "%d" % len(rings))
    cek("mesh tertutup", closed(allp), "%d poligon" % len(allp))

    vol = signed_volume(verts, allp)
    path = sum(math.dist(pts[i], pts[i + 1]) for i in range(len(pts) - 1))
    a_poly = 0.5 * wseg * (wire / 2) ** 2 * math.sin(TAU / wseg)
    lo = a_poly * path * 0.95
    hi = math.pi * (wire / 2) ** 2 * got_l * 1.001
    cek("volume mesh di antara batas faceted & bulat",
        lo < abs(vol) < hi,
        "%.1f mm3 (batas %.1f .. %.1f)" % (abs(vol), lo, hi))
    cek("winding mengarah keluar (volume positif)", vol > 0, "%.1f" % vol)

    # jarak tiap vertex ke centerline terdekat harus = radius
    worst = 0.0
    for v in verts:
        best = min(math.dist(v, p) for p in pts)
        worst = max(worst, abs(best - wire / 2))
    cek("semua vertex berjarak r dari centerline", worst < 1e-9,
        "maks selisih %.2e mm" % worst)

    # tutup ujung harus planar
    for idx, ring in enumerate((rings[0], rings[-1])):
        p0, p1, p2 = verts[ring[0]], verts[ring[1]], verts[ring[2]]
        nrm = normalize(cross(sub(p1, p0), sub(p2, p0)))
        flat = max(abs(dot(sub(verts[i], p0), nrm)) for i in ring)
        cek("tutup %s planar" % ("bawah" if idx == 0 else "atas"),
            flat < 1e-9, "maks %.2e mm" % flat)

    zb = [v[2] for v in verts]
    cek("mesh di dalam tinggi coil", min(zb) > -wire and max(zb) < h + wire,
        "z %.3f .. %.3f" % (min(zb), max(zb)))

    # OD / ID mesh vs teori
    rs = [math.hypot(v[0], v[1]) for v in verts]
    cek("OD mesh = Dm + d", abs(max(rs) * 2 - (dm + wire)) < 0.05 * (dm + wire),
        "%.3f mm (teori %.1f)" % (max(rs) * 2, dm + wire))
    cek("ID mesh = Dm - d", abs(min(rs) * 2 - (dm - wire)) < 0.05 * (dm - wire),
        "%.3f mm (teori %.1f)" % (min(rs) * 2, dm - wire))

    # kasus ekstrem: 1 lilitan, dan helix sangat rapat (p kecil)
    p1 = polyline(dm, pitch, 1.0, 24)
    v1, b1, r1 = build(p1, 1.5, 8)
    cek("1 lilitan tetap tertutup", closed(b1 + caps(r1)),
        "%d face" % (len(b1) + 2))

    p2 = polyline(dm, 0.5, 40.0, 48)      # pitch rapat
    v2, b2, r2 = build(p2, 0.2, 8)
    cek("pitch rapat: mesh tetap tertutup", closed(b2 + caps(r2)), "")

    bad = 0
    for name, ok, detail in results:
        if not ok:
            bad += 1
        print("%-4s %-40s %s" % ("PASS" if ok else "GAGAL", name, detail))
    print("")
    print("SEMUA OK" if bad == 0 else "ADA %d YANG GAGAL" % bad)
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
