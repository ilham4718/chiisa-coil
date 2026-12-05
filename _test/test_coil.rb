# encoding: UTF-8
# Uji headless modul murni Chiisa Coil (helix.rb + sweep.rb) dengan Ruby asli.
# Tidak butuh SketchUp: kedua berkas itu tidak memakai API SketchUp.
#
# Jalankan: ruby _test/test_coil.rb

$LOAD_PATH.unshift File.expand_path(File.join(__dir__, '..', 'chiisa_coil'))
require 'helix'
require 'sweep'

H = Chiisa::Coil::Helix
S = Chiisa::Coil::Sweep

$pass = 0
$fail = 0

def cek(name, ok, detail = '')
  if ok
    $pass += 1
    puts format('PASS  %-46s %s', name, detail)
  else
    $fail += 1
    puts format('GAGAL %-46s %s', name, detail)
  end
  ok
end

def close?(a, b, tol = 1.0e-9)
  (a - b).abs <= tol
end

def dist(a, b)
  Math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)
end

def path_length(pts)
  total = 0.0
  i = 0
  while i < pts.length - 1
    total += dist(pts[i], pts[i + 1])
    i += 1
  end
  total
end

def run_case(dm, pitch, turns, wire, seg, wseg, label)
  pts  = H.polyline(dm, pitch, turns, seg)
  r    = wire / 2.0
  data = S.build(pts, r, wseg)
  allp = S.all_polys(data)
  vol  = S.volume(data[:verts], allp)
  path = path_length(pts)
  a_poly = 0.5 * wseg * r * r * Math.sin(2.0 * Math::PI / wseg)
  lo = a_poly * path * 0.95
  hi = Math::PI * r * r * H.wire_length(dm, pitch, turns) * 1.001

  good = vol > lo && vol < hi
  cek('volume di dalam batas ' + label, good,
      format('%.1f mm3 (%.1f .. %.1f)', vol, lo, hi))
  cek('mesh tertutup ' + label, S.closed?(allp), allp.length.to_s + ' poligon')
  cek('sisi luar ' + label, vol > 0.0, format('%.1f', vol))
end

puts '--- matematika helix ---'
dm, pitch, turns, wire = 20.0, 5.0, 10.0, 3.0
seg, wseg = 24, 12
r = dm / 2.0
h = turns * pitch

cek('H = N.p', close?(H.height_from_turns(turns, pitch), 50.0, 1.0e-12),
    format('%.2f mm', h))

exp_l = Math.sqrt(h * h + (2.0 * Math::PI * r * turns) ** 2)
got_l = H.wire_length(dm, pitch, turns)
cek('panjang kawat', close?(got_l, exp_l, 1.0e-9),
    format('%.3f mm', got_l))
cek('panjang kawat > 2.pi.R.N', got_l > 2.0 * Math::PI * r * turns,
    format('%.2f > %.2f', got_l, 2.0 * Math::PI * r * turns))

exp_a = Math.atan2(pitch, 2.0 * Math::PI * r) * 180.0 / Math::PI
cek('sudut pitch', close?(H.pitch_angle_deg(dm, pitch), exp_a, 1.0e-9),
    format('%.3f deg', exp_a))

cc = pitch / (2.0 * Math::PI)
exp_rc = (r * r + cc * cc) / r
cek('radius kelengkungan', close?(H.curvature_radius(dm, pitch), exp_rc, 1.0e-12),
    format('%.4f mm', exp_rc))

cek('turns dari tinggi', close?(H.turns_from_height(50.0, 5.0), 10.0, 1.0e-12), '10')
cek('turns dari tinggi (p = 0)', H.turns_from_height(50.0, 0.0) == 0.0, '0')

pts = H.polyline(dm, pitch, turns, seg)
n_steps = H.steps(turns, seg)
cek('jumlah titik', pts.length == n_steps + 1, pts.length.to_s + ' titik')
cek('jumlah edge', pts.length - 1 == H.edge_count_line(turns, seg), '')
cek('ujung z = H', close?(pts[-1][2], h), format('%.4f', pts[-1][2]))
cek('ujung balik ke sudut 0',
    close?(pts[-1][0], r, 1.0e-9) && pts[-1][1].abs < 1.0e-9,
    format('x %.4f y %.4f', pts[-1][0], pts[-1][1]))
cek('titik awal (R,0,0)',
    close?(pts[0][0], r, 1.0e-12) && pts[0][2].abs < 1.0e-12, '')
cek('steps tidak nol walau lilitan 0,25',
    H.steps(0.25, 12) == 3, H.steps(0.25, 12).to_s)

ptsl = H.polyline(dm, pitch, turns, seg, -1)
cek('putar kiri = cermin', close?(ptsl[1][1], -pts[1][1], 1.0e-12),
    format('%.4f vs %.4f', ptsl[1][1], pts[1][1]))
cek('putar kiri: z sama', close?(ptsl[-1][2], h), '')

puts ''
puts '--- mesh kawat ---'
data = S.build(pts, wire / 2.0, wseg)
body = data[:polys]
all  = S.all_polys(data)

cek('jumlah ring', data[:rings].length == pts.length, data[:rings].length.to_s)
cek('poligon dinding', body.length == n_steps * wseg, body.length.to_s)
cek('face total = steps*wseg + 2',
    all.length == H.face_count_3d(turns, seg, wseg), all.length.to_s)
cek('mesh tertutup', S.closed?(all), all.length.to_s + ' poligon')

vol = S.volume(data[:verts], all)
path = path_length(pts)
a_poly = 0.5 * wseg * (wire / 2.0) ** 2 * Math.sin(2.0 * Math::PI / wseg)
lo = a_poly * path * 0.95
hi = Math::PI * (wire / 2.0) ** 2 * got_l * 1.001
cek('volume antara faset & bulat', vol > lo && vol < hi,
    format('%.1f mm3 (%.1f .. %.1f)', vol, lo, hi))
cek('winding keluar (volume positif)', vol > 0.0, format('%.1f', vol))

worst = 0.0
data[:verts].each do |v|
  best = 1.0e18
  pts.each { |p| d = dist(v, p); best = d if d < best }
  d = (best - wire / 2.0).abs
  worst = d if d > worst
end
cek('semua vertex berjarak r dari centerline', worst < 1.0e-9,
    format('maks %.2e mm', worst))

[0, -1].each_with_index do |idx, i|
  ring = data[:rings][idx]
  p0 = data[:verts][ring[0]]
  p1 = data[:verts][ring[1]]
  p2 = data[:verts][ring[2]]
  u = [p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]]
  w = [p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2]]
  nrm = S.normalize(S.cross(u, w))
  flat = 0.0
  ring.each do |j|
    v = data[:verts][j]
    d = S.dot([v[0] - p0[0], v[1] - p0[1], v[2] - p0[2]], nrm).abs
    flat = d if d > flat
  end
  cek('tutup ' + (i.zero? ? 'bawah' : 'atas') + ' planar', flat < 1.0e-9,
      format('maks %.2e mm', flat))
end

zs = data[:verts].map { |v| v[2] }
cek('mesh di dalam tinggi coil', zs.min > -wire && zs.max < h + wire,
    format('z %.3f .. %.3f', zs.min, zs.max))

rs = data[:verts].map { |v| Math.sqrt(v[0] * v[0] + v[1] * v[1]) }
cek('OD mesh = Dm + d', (rs.max * 2.0 - (dm + wire)).abs < 0.05 * (dm + wire),
    format('%.3f mm', rs.max * 2.0))
cek('ID mesh = Dm - d', (rs.min * 2.0 - (dm - wire)).abs < 0.05 * (dm - wire),
    format('%.3f mm', rs.min * 2.0))

puts ''
puts '--- validasi input ---'
v = H.check(:dm => 20.0, :pitch => 5.0, :turns => 10.0, :seg => 24,
            :three_d => true, :wire => 3.0, :wseg => 12)
cek('setelan wajar tanpa error', v[:errors].empty?, v[:errors].join('; '))
cek('setelan wajar tanpa warning', v[:warnings].empty?, v[:warnings].join('; '))

v = H.check(:dm => 4.0, :pitch => 5.0, :turns => 10.0, :seg => 24,
            :three_d => true, :wire => 4.0, :wseg => 12)
cek('kawat >= Dm ditolak', !v[:errors].empty?, v[:errors].join('; '))

v = H.check(:dm => 20.0, :pitch => 2.5, :turns => 10.0, :seg => 24,
            :three_d => true, :wire => 3.0, :wseg => 12)
cek('pitch <= kawat memicu warning',
    v[:errors].empty? && !v[:warnings].empty?, v[:warnings].join('; '))

v = H.check(:dm => 20.0, :pitch => 5.0, :turns => 10.0, :seg => 24,
            :three_d => false, :wire => 0.0, :wseg => 0)
cek('mode garis tanpa kawat valid', v[:errors].empty?, v[:errors].join('; '))

v = H.check(:dm => 0.0, :pitch => 0.0, :turns => 0.1, :seg => 24,
            :three_d => false)
cek('input kosong ditolak', v[:errors].length >= 3,
    v[:errors].length.to_s + ' error')

v = H.check(:dm => 20.0, :pitch => 5.0, :turns => 300.0, :seg => 72,
            :three_d => true, :wire => 2.0, :wseg => 24)
cek('terlalu berat ditolak', !v[:errors].empty?, v[:errors].join('; '))

puts ''
puts '--- beberapa setelan ---'
run_case(20.0, 5.0, 10.0, 3.0, 24, 12, 'D20 d3 p5 N10')
run_case(10.0, 0.5, 20.0, 1.0, 48, 8, 'D10 d1 p0.5 N20')
run_case(6.0, 3.0, 5.0, 2.0, 12, 6, 'D6 d2 p3 N5')
run_case(30.0, 20.0, 4.0, 8.0, 36, 16, 'D30 d8 p20 N4')
run_case(20.0, 0.5, 40.0, 0.2, 48, 8, 'D20 d0.2 p0.5 N40')
run_case(50.0, 10.0, 2.0, 10.0, 36, 24, 'D50 d10 p10 N2')
run_case(20.0, 2.5, 10.0, 5.0, 24, 12, 'D20 d5 p2.5 N10')
run_case(8.0, 8.0, 3.0, 7.5, 36, 20, 'D8 d7.5 p8 N3')

puts ''
puts '--- edge case ---'
one = H.polyline(20.0, 5.0, 1.0, 24)
d1 = S.build(one, 1.5, 8)
cek('1 lilitan tetap tertutup', S.closed?(S.all_polys(d1)), '')

t = S.build(one, 1.5, 3)
cek('wseg 3 tetap tertutup', S.closed?(S.all_polys(t)), '')

cek('turns minimal 0.25 diterima',
    H.check(:dm => 20.0, :pitch => 5.0, :turns => 0.25, :seg => 24,
            :three_d => false)[:errors].empty?, '')

info = H.info(20.0, 5.0, 10.0, 3.0)
cek('info: OD', close?(info[:od], 23.0), format('%.2f', info[:od]))
cek('info: ID', close?(info[:id], 17.0), format('%.2f', info[:id]))
cek('info: tinggi', close?(info[:height], 50.0), format('%.2f', info[:height]))

puts ''
puts format('TOTAL %d PASS, %d GAGAL', $pass, $fail)
exit($fail.zero? ? 0 : 1)
