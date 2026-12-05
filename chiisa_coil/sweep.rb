# encoding: UTF-8
# Sweep penampang bulat (kawat) sepanjang polyline helix.
#
# Frame memakai parallel transport (proyeksi frame sebelumnya ke bidang
# tegak lurus tangent baru), bukan frame Frenet. Frenet punya titik balik
# di helix (torsi konstan) sehingga penampang bisa terpelintir; parallel
# transport memberi tabung yang bersih.
#
# File ini TIDAK memakai API SketchUp (hanya array [x, y, z]) supaya
# mesh-nya bisa diperiksa volume & kerapatannya tanpa membuka SketchUp.

module Chiisa
  module Coil
    module Sweep
      TAU = 2.0 * Math::PI

      module_function

      def length(v)
        Math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
      end

      def normalize(v)
        l = length(v)
        return [0.0, 0.0, 0.0] if l < 1.0e-12
        [v[0] / l, v[1] / l, v[2] / l]
      end

      def cross(a, b)
        [a[1] * b[2] - a[2] * b[1],
         a[2] * b[0] - a[0] * b[2],
         a[0] * b[1] - a[1] * b[0]]
      end

      def dot(a, b)
        a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
      end

      # Vektor sembarang yang tegak lurus t.
      def perpendicular(t)
        ax = t[0].abs
        ay = t[1].abs
        az = t[2].abs
        a = if ay <= ax && ay <= az
              [0.0, 1.0, 0.0]
            elsif ax <= az
              [1.0, 0.0, 0.0]
            else
              [0.0, 0.0, 1.0]
            end
        normalize(cross(t, a))
      end

      # Tangent di tiap titik polyline (beda tengah, ujung satu sisi).
      def tangents(points)
        n = points.length
        out = []
        i = 0
        while i < n
          if i == 0
            d = [points[1][0] - points[0][0],
                 points[1][1] - points[0][1],
                 points[1][2] - points[0][2]]
          elsif i == n - 1
            d = [points[i][0] - points[i - 1][0],
                 points[i][1] - points[i - 1][1],
                 points[i][2] - points[i - 1][2]]
          else
            d = [points[i + 1][0] - points[i - 1][0],
                 points[i + 1][1] - points[i - 1][1],
                 points[i + 1][2] - points[i - 1][2]]
          end
          out << normalize(d)
          i += 1
        end
        out
      end

      # Array frame [normal, binormal] per titik, hasil parallel transport.
      def frames(tangents)
        n = tangents.length
        t0 = tangents[0]
        n0 = perpendicular(t0)
        out = [[n0, cross(t0, n0)]]
        i = 1
        while i < n
          t = tangents[i]
          prev = out[i - 1][0]
          d = dot(prev, t)
          v = [prev[0] - t[0] * d, prev[1] - t[1] * d, prev[2] - t[2] * d]
          l = length(v)
          if l < 1.0e-9
            v = perpendicular(t)
          else
            v = [v[0] / l, v[1] / l, v[2] / l]
          end
          out << [v, cross(t, v)]
          i += 1
        end
        out
      end

      # Hasil: { :verts, :polys (dinding tabung saja), :rings (indeks tiap
      # ring, dipakai untuk menutup ujung) }
      def build(points, radius, wseg)
        n = points.length
        return nil if n < 2 || wseg < 3 || radius <= 0.0

        ts = tangents(points)
        fs = frames(ts)

        verts = []
        rings = []
        i = 0
        while i < n
          c  = points[i]
          nn = fs[i][0]
          bb = fs[i][1]
          ring = []
          k = 0
          while k < wseg
            a  = TAU * k / wseg
            ca = Math.cos(a) * radius
            sa = Math.sin(a) * radius
            ring << verts.length
            verts << [c[0] + nn[0] * ca + bb[0] * sa,
                      c[1] + nn[1] * ca + bb[1] * sa,
                      c[2] + nn[2] * ca + bb[2] * sa]
            k += 1
          end
          rings << ring
          i += 1
        end

        polys = []
        i = 0
        while i < n - 1
          a = rings[i]
          b = rings[i + 1]
          k = 0
          while k < wseg
            k2 = (k + 1) % wseg
            polys << [a[k], a[k2], b[k2], b[k]]
            k += 1
          end
          i += 1
        end

        { :verts => verts, :polys => polys, :rings => rings }
      end

      # Dua tutup ujung, tegak lurus arah kawat.
      def caps(rings)
        first = rings[0]
        last  = rings[rings.length - 1]
        [first.reverse, last.dup]
      end

      def all_polys(data)
        data[:polys] + caps(data[:rings])
      end

      # Volume mesh (teorema divergensi), satuan ikut satuan titik.
      def volume(verts, polys)
        vol = 0.0
        polys.each do |p|
          a = verts[p[0]]
          i = 1
          while i < p.length - 1
            b = verts[p[i]]
            c = verts[p[i + 1]]
            vol += dot(a, cross(b, c)) / 6.0
            i += 1
          end
        end
        vol.abs
      end

      # Tiap sisi dipakai tepat 2 poligon = mesh tertutup rapat.
      def closed?(polys)
        count = {}
        polys.each do |p|
          i = 0
          while i < p.length
            a = p[i]
            b = p[(i + 1) % p.length]
            key = a < b ? [a, b] : [b, a]
            count[key] = (count[key] || 0) + 1
            i += 1
          end
        end
        count.each_value { |v| return false if v != 2 }
        true
      end
    end
  end
end
