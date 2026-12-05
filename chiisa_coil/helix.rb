# encoding: UTF-8
# Matematika helix coil (pegas) - TANPA API SketchUp supaya bisa diuji
# terpisah dari SketchUp.
#
# Konvensi: sumbu coil = +Z, titik awal lilitan di (R, 0, 0), alas z = 0.
#   R  = setengah diameter lilitan (pitch diameter / diameter sumbu kawat)
#   p  = jarak antar pitch (naik axial per satu putaran)
#   N  = jumlah lilitan
#   H  = N * p  (tinggi axial coil)
#
# Gaya bahasa Ruby 2.2 (SketchUp 2018): tanpa &. , tanpa Array#sum,
# tanpa String#match?, tanpa <<~.

module Chiisa
  module Coil
    module Helix
      TAU        = 2.0 * Math::PI
      MM_TO_INCH = 1.0 / 25.4

      MIN_TURNS = 0.25
      MAX_FACES = 200_000

      module_function

      # Titik helix pada parameter t (satuan = putaran, 0..N).
      # hand = 1 -> putar kanan, -1 -> putar kiri.
      def point(dm, pitch, t, hand = 1)
        r = 0.5 * dm
        a = hand * TAU * t
        [r * Math.cos(a), r * Math.sin(a), pitch * t]
      end

      def turns_from_height(height, pitch)
        return 0.0 if pitch.nil? || pitch <= 0.0
        height / pitch
      end

      def height_from_turns(turns, pitch)
        turns * pitch
      end

      # Panjang kawat kalau diluruskan: akar(H^2 + (2.pi.R.N)^2)
      def wire_length(dm, pitch, turns)
        r = 0.5 * dm
        a = turns * pitch
        b = TAU * r * turns
        Math.sqrt(a * a + b * b)
      end

      # Sudut naik helix terhadap bidang datar (derajat).
      def pitch_angle_deg(dm, pitch)
        r = 0.5 * dm
        Math.atan2(pitch, TAU * r) * 180.0 / Math::PI
      end

      # Radius kelengkungan helix, konstan di sepanjang kurva.
      # kappa = R / (R^2 + c^2), c = p / (2.pi)
      def curvature_radius(dm, pitch)
        r = 0.5 * dm
        c = pitch / TAU
        (r * r + c * c) / r
      end

      # Jumlah segmen arah lilit. Harus bulat supaya ujung lilitan pas
      # kembali ke sudut 0 (bukan setengah jalan).
      def steps(turns, seg_per_turn)
        n = (turns * seg_per_turn).round
        n = 1 if n < 1
        n
      end

      def polyline(dm, pitch, turns, seg_per_turn, hand = 1)
        n = steps(turns, seg_per_turn)
        pts = []
        i = 0
        while i <= n
          pts << point(dm, pitch, (turns * i) / n, hand)
          i += 1
        end
        pts
      end

      def face_count_3d(turns, seg_per_turn, wseg)
        steps(turns, seg_per_turn) * wseg + 2
      end

      def edge_count_line(turns, seg_per_turn)
        steps(turns, seg_per_turn)
      end

      # ------------------------------------------------------------------
      # Validasi. Mengembalikan { :errors => [...], :warnings => [...] }.
      # opts wajib: :dm :pitch :turns :seg ; 3D: :three_d :wire :wseg
      # ------------------------------------------------------------------
      def check(opts)
        errors = []
        warnings = []

        dm    = opts[:dm].to_f
        pitch = opts[:pitch].to_f
        turns = opts[:turns].to_f
        seg   = opts[:seg].to_i
        three_d = opts[:three_d] ? true : false
        wire  = opts[:wire].to_f
        wseg  = opts[:wseg].to_i

        errors << 'Diameter lilitan harus lebih dari 0.' if dm <= 0.0
        errors << 'Jarak antar pitch harus lebih dari 0.' if pitch <= 0.0

        if turns < MIN_TURNS - 1.0e-9
          errors << format('Jumlah lilitan minimal %.2f.', MIN_TURNS)
        end

        errors << 'Segmen per putaran minimal 3.' if seg < 3

        if three_d
          errors << 'Diameter kawat harus lebih dari 0.' if wire <= 0.0
          errors << 'Segmen kawat minimal 3.' if wseg < 3

          if wire > 0.0 && dm > 0.0 && wire >= dm
            errors << 'Diameter kawat harus lebih kecil dari diameter lilitan ' \
                      '(kalau tidak, kawat menembus sumbu).'
          end

          if wire > 0.0 && dm > 0.0 && pitch > 0.0 &&
             (wire / 2.0) >= curvature_radius(dm, pitch)
            errors << 'Kawat terlalu tebal untuk radius lilitan sebesar itu.'
          end

          if wire > 0.0 && pitch > 0.0 && pitch <= wire
            warnings << 'Jarak antar pitch <= diameter kawat: lilitan akan ' \
                        'saling menempel atau tumpang tindih.'
          end

          faces = face_count_3d(turns, seg, wseg)
          if faces > MAX_FACES
            errors << format('Terlalu berat: %d face (batas %d). ' \
                             'Kurangi lilitan atau besarkan segmen.',
                             faces, MAX_FACES)
          end
        end

        { :errors => errors, :warnings => warnings }
      end

      # Angka ringkas yang dipakai dialog & pesan status.
      def info(dm, pitch, turns, wire)
        {
          :height  => height_from_turns(turns, pitch),
          :turns   => turns,
          :wire_length => wire_length(dm, pitch, turns),
          :pitch_angle => pitch_angle_deg(dm, pitch),
          :od      => dm + wire,
          :id      => dm - wire
        }
      end
    end
  end
end
