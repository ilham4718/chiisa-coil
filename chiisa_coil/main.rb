# encoding: UTF-8
# Chiisa Coil - generator helix (garis) dan coil kawat 3D untuk SketchUp.
#
# Menu: Extensions > Chiisa Coil
#
# Semua geometri dibangun tanpa operasi boolean, jadi tidak butuh
# SketchUp Pro. Satuan input: mm. Sumbu coil = +Z, alas di z = 0.

require 'sketchup.rb'
require File.join(__dir__, 'helix.rb')
require File.join(__dir__, 'sweep.rb')
require File.join(__dir__, 'dialog.rb')

module Chiisa
  module Coil
    PLUGIN_NAME  = 'Chiisa Coil'
    VERSION      = '0.1.0'
    DEFAULT_SEG  = 24
    DEFAULT_WSEG = 12

    module_function

    # ------------------------------------------------------------------
    # Setelan terakhir (disimpan per model, seperti Chiisa Fastener).
    # ------------------------------------------------------------------
    def store_settings(hash)
      model = Sketchup.active_model
      return if model.nil?
      begin
        model.set_attribute('chiisa_coil', 'last', hash)
      rescue StandardError
        nil
      end
    end

    def last_settings
      model = Sketchup.active_model
      return {} if model.nil?
      begin
        model.get_attribute('chiisa_coil', 'last', {})
      rescue StandardError
        {}
      end
    end

    # ------------------------------------------------------------------
    # Format angka: 2 desimal, nol di belakang dibuang.
    # ------------------------------------------------------------------
    def fmt(v, dec = 2)
      s = format('%.' + dec.to_s + 'f', v.to_f)
      s = s.sub(/0+$/, '')
      s = s.sub(/\.$/, '')
      s = '0' if s.empty? || s == '-0'
      s
    end

    def label_for(three_d, dm, pitch, turns, wire, seg, wseg)
      s = three_d ? 'Coil3D' : 'Coil'
      s += ' D' + fmt(dm)
      s += ' d' + fmt(wire) if three_d
      s += ' p' + fmt(pitch)
      s += ' N' + fmt(turns)
      s += ' s' + seg.to_s if seg != DEFAULT_SEG
      s += ' w' + wseg.to_s if three_d && wseg != DEFAULT_WSEG
      s
    end

    # ------------------------------------------------------------------
    # Mesh kawat -> PolygonMesh -> faces di grup.
    # ------------------------------------------------------------------
    def build_tube(ents, pts_mm, radius_mm, wseg, mm)
      data = Sweep.build(pts_mm, radius_mm, wseg)
      raise 'mesh kawat gagal dibuat (parameter tidak valid)' if data.nil?

      verts = data[:verts]
      polys = data[:polys]

      pm = Geom::PolygonMesh.new(verts.length, polys.length + 2)
      ids = []
      verts.each do |v|
        ids << pm.add_point(Geom::Point3d.new(v[0] * mm, v[1] * mm, v[2] * mm))
      end
      polys.each do |p|
        pm.add_polygon(*p.map { |i| ids[i] })
      end
      ents.add_faces_from_mesh(pm, 0)

      # Haluskan seluruh dinding tabung. Tanpa ini tabung terlihat berfaset
      # kalau segmen kawat sedikit.
      ents.grep(Sketchup::Edge).each do |e|
        e.smooth = true
        e.soft = true
      end

      data
    end

    # Tutup ujung kawat, dipotong datar tegak lurus arah kawat.
    def add_caps(ents, data, mm)
      verts = data[:verts]
      rings = data[:rings]
      last  = rings.length - 1
      [rings[0].reverse, rings[last]].each do |ring|
        pts = ring.map do |i|
          v = verts[i]
          Geom::Point3d.new(v[0] * mm, v[1] * mm, v[2] * mm)
        end
        face = ents.add_face(pts)
        next unless face.is_a?(Sketchup::Face)
        # bibir tutup dibuat tajam supaya shading tidak menyatu dengan
        # permukaan tabung
        face.edges.each do |e|
          e.smooth = false
          e.soft = false
        end
      end
    end

    # ------------------------------------------------------------------
    # Generate coil.
    # opts: :three_d :dm :pitch :turns :seg :wire :wseg :hand
    # Hasil: Hash { :group, :label, :warnings } atau nil kalau gagal.
    # ------------------------------------------------------------------
    def generate(opts)
      model = Sketchup.active_model
      return nil if model.nil?

      three_d = opts[:three_d] ? true : false
      dm    = opts[:dm].to_f
      pitch = opts[:pitch].to_f
      turns = opts[:turns].to_f
      seg   = opts[:seg].to_i
      seg   = DEFAULT_SEG if seg <= 0
      wire  = three_d ? opts[:wire].to_f : 0.0
      wseg  = three_d ? opts[:wseg].to_i : 0
      wseg  = DEFAULT_WSEG if three_d && wseg <= 0
      hand  = opts[:hand].to_i < 0 ? -1 : 1

      check = Helix.check(:dm => dm, :pitch => pitch, :turns => turns,
                          :seg => seg, :three_d => three_d,
                          :wire => wire, :wseg => wseg)
      unless check[:errors].empty?
        UI.messagebox(check[:errors].join("\n"))
        return nil
      end

      mm = Helix::MM_TO_INCH
      pts = Helix.polyline(dm, pitch, turns, seg, hand)
      label = label_for(three_d, dm, pitch, turns, wire, seg, wseg)

      group = nil
      model.start_operation('Chiisa Coil: buat coil', true)
      begin
        group = model.active_entities.add_group
        ents = group.entities

        if three_d
          data = build_tube(ents, pts, wire / 2.0, wseg, mm)
          add_caps(ents, data, mm)
        else
          ents.add_edges(pts.map do |p|
            Geom::Point3d.new(p[0] * mm, p[1] * mm, p[2] * mm)
          end)
        end

        group.name = label
        group.set_attribute('chiisa_coil', 'params', {
          'three_d' => three_d ? 1 : 0,
          'dm' => dm, 'pitch' => pitch, 'turns' => turns,
          'wire' => wire, 'seg' => seg, 'wseg' => wseg, 'hand' => hand
        })
        model.commit_operation
      rescue StandardError => e
        begin
          model.abort_operation
        rescue StandardError
          nil
        end
        UI.messagebox('Gagal membuat coil: ' + e.message)
        return nil
      end

      store_settings(
        'three_d' => three_d ? 1 : 0,
        'dm' => dm, 'pitch' => pitch, 'turns' => turns,
        'wire' => wire, 'seg' => seg, 'wseg' => wseg, 'hand' => hand
      )

      begin
        model.selection.clear
        model.selection.add(group)
      rescue StandardError
        nil
      end

      info = Helix.info(dm, pitch, turns, wire)
      Sketchup.status_text = format(
        '%s  |  H %s mm  |  kawat %s mm  |  %d face',
        label, fmt(info[:height]), fmt(info[:wire_length]),
        three_d ? Helix.face_count_3d(turns, seg, wseg) : 0
      )

      { :group => group, :label => label,
        :warnings => check[:warnings], :info => info }
    end

    # ------------------------------------------------------------------
    # Uji mandiri: hitung matematika, periksa mesh, lalu coba bangun di
    # model dan hapus lagi. Tidak menyisakan geometri.
    # ------------------------------------------------------------------
    def self_test
      lines = []
      ok_all = true

      add = lambda do |name, ok, detail|
        lines << format('%-34s %-6s %s', name, ok ? 'PASS' : 'GAGAL', detail.to_s)
        ok_all = false unless ok
      end

      dm, pitch, turns, wire = 20.0, 5.0, 10.0, 3.0
      seg, wseg = 24, 12
      r  = dm / 2.0
      h  = turns * pitch
      n_steps = Helix.steps(turns, seg)

      # --- 1. matematika helix -----------------------------------------
      lines << '--- matematika ---'
      add.call('tinggi axial H', (Helix.height_from_turns(turns, pitch) - h).abs < 1.0e-9,
               format('%s mm', fmt(h)))

      exp_l = Math.sqrt(h * h + (2.0 * Math::PI * r * turns) ** 2)
      got_l = Helix.wire_length(dm, pitch, turns)
      add.call('panjang kawat', (got_l - exp_l).abs < 1.0e-6,
               format('%s mm vs %s', fmt(got_l), fmt(exp_l)))

      exp_a = Math.atan2(pitch, 2.0 * Math::PI * r) * 180.0 / Math::PI
      got_a = Helix.pitch_angle_deg(dm, pitch)
      add.call('sudut pitch', (got_a - exp_a).abs < 1.0e-9,
               format('%s deg', fmt(got_a)))

      c = pitch / (2.0 * Math::PI)
      exp_rc = (r * r + c * c) / r
      got_rc = Helix.curvature_radius(dm, pitch)
      add.call('radius kelengkungan', (got_rc - exp_rc).abs < 1.0e-9,
               format('%s mm', fmt(got_rc)))

      pts = Helix.polyline(dm, pitch, turns, seg)
      add.call('jumlah titik polyline', pts.length == n_steps + 1,
               format('%d titik, %d edge', pts.length, pts.length - 1))
      add.call('ujung helix di z = H', (pts[pts.length - 1][2] - h).abs < 1.0e-9,
               format('z %s vs %s', fmt(pts[pts.length - 1][2]), fmt(h)))
      add.call('ujung helix balik ke sudut 0',
               (pts[pts.length - 1][0] - r).abs < 1.0e-6 &&
               pts[pts.length - 1][1].abs < 1.0e-6,
               format('x %s', fmt(pts[pts.length - 1][0])))

      # helix kiri harus cermin
      pts_l = Helix.polyline(dm, pitch, turns, seg, -1)
      add.call('coil putar kiri = cermin',
               (pts_l[1][1] + pts[1][1]).abs < 1.0e-9,
               format('y %s vs %s', fmt(pts_l[1][1]), fmt(pts[1][1])))

      # --- 2. mesh kawat (tanpa SketchUp) -------------------------------
      lines << '--- mesh kawat ---'
      data = Sweep.build(pts, wire / 2.0, wseg)
      body = data[:polys]
      all  = Sweep.all_polys(data)

      add.call('jumlah ring', data[:rings].length == pts.length,
               format('%d ring', data[:rings].length))
      add.call('mesh tertutup rapat', Sweep.closed?(all),
               format('%d poligon', all.length))

      vol = Sweep.volume(data[:verts], all)

      # Batas bawah: tabung berfaset (penampang segi-n). Batas atas: tabung
      # bulat sempurna dengan panjang kawat analitik. Volume mesh harus
      # berada di antara keduanya kalau sweep-nya benar.
      path = 0.0
      i = 0
      while i < pts.length - 1
        dx = pts[i + 1][0] - pts[i][0]
        dy = pts[i + 1][1] - pts[i][1]
        dz = pts[i + 1][2] - pts[i][2]
        path += Math.sqrt(dx * dx + dy * dy + dz * dz)
        i += 1
      end
      a_poly = 0.5 * wseg * (wire / 2.0) ** 2 * Math.sin(2.0 * Math::PI / wseg)
      lo = a_poly * path * 0.95
      hi = Math::PI * (wire / 2.0) ** 2 * got_l * 1.001
      add.call('volume mesh antara faset & bulat',
               vol > lo && vol < hi,
               format('%s mm3 (batas %s .. %s)',
                      fmt(vol, 1), fmt(lo, 1), fmt(hi, 1)))

      zs = data[:verts].map { |v| v[2] }
      add.call('mesh tidak keluar dari tinggi coil',
               zs.min > -wire && zs.max < h + wire,
               format('z %s .. %s', fmt(zs.min), fmt(zs.max)))

      # --- 3. pembangunan nyata di SketchUp ----------------------------
      lines << '--- di SketchUp ---'
      model = Sketchup.active_model
      if model.nil?
        add.call('model aktif', false, 'tidak ada model')
      else
        g_line = nil
        g_3d   = nil
        begin
          res = generate(:three_d => false, :dm => dm, :pitch => pitch,
                         :turns => turns, :seg => seg)
          g_line = res[:group] if res

          if g_line.nil?
            add.call('coil garis', false, 'generate gagal')
          else
            edges = g_line.entities.grep(Sketchup::Edge)
            bb = g_line.bounds
            add.call('coil garis: jumlah edge', edges.length == n_steps,
                     format('%d edge', edges.length))
            add.call('coil garis: tinggi = H',
                     (bb.height * 25.4 - h).abs < 0.05,
                     format('%s mm', fmt(bb.height * 25.4)))
            add.call('coil garis: lebar = Dm',
                     (bb.width * 25.4 - dm).abs < 0.05,
                     format('%s mm', fmt(bb.width * 25.4)))
          end

          res = generate(:three_d => true, :dm => dm, :pitch => pitch,
                         :turns => turns, :wire => wire,
                         :seg => seg, :wseg => wseg)
          g_3d = res[:group] if res

          if g_3d.nil?
            add.call('coil 3D', false, 'generate gagal')
          else
            faces = g_3d.entities.grep(Sketchup::Face)
            bb = g_3d.bounds
            exp_faces = Helix.face_count_3d(turns, seg, wseg)
            add.call('coil 3D: jumlah face', faces.length == exp_faces,
                     format('%d face', faces.length))
            add.call('coil 3D: lebar = Dm + d',
                     (bb.width * 25.4 - (dm + wire)).abs < 0.05 * (dm + wire),
                     format('%s mm', fmt(bb.width * 25.4)))
            add.call('coil 3D: tinggi wajar (H .. H+d)',
                     bb.height * 25.4 >= h - 0.05 &&
                     bb.height * 25.4 <= h + wire + 0.05,
                     format('%s mm', fmt(bb.height * 25.4)))
            solid = begin
                      g_3d.manifold?
                    rescue StandardError
                      nil
                    end
            add.call('coil 3D: solid', solid == true,
                     solid.nil? ? 'tidak bisa diperiksa' : solid.to_s)
          end
        rescue StandardError => e
          add.call('pembangunan di SketchUp', false, 'ERROR ' + e.message)
        ensure
          begin
            model.start_operation('Chiisa Coil self-test: bersihkan', true)
            [g_line, g_3d].each do |g|
              next if g.nil?
              begin
                model.active_entities.erase_entities(g) if g.valid?
              rescue StandardError
                nil
              end
            end
            model.commit_operation
          rescue StandardError
            nil
          end
        end
      end

      lines << ''
      lines << (ok_all ? 'SEMUA OK' : 'ADA YANG GAGAL')
      lines << ('Chiisa Coil v' + VERSION)
      UI.messagebox(lines.join("\n"))
      ok_all
    end

    def show_help
      UI.messagebox(
        "Chiisa Coil v" + VERSION + "\n\n" \
        "1. Extensions > Chiisa Coil > Buat Coil.\n" \
        "2. Pilih tab Line atau 3D.\n" \
        "3. Isi diameter lilitan, jarak antar pitch, lalu jumlah lilitan\n" \
        "   ATAU tinggi axial (yang tidak dipakai otomatis mati).\n" \
        "4. Mode 3D: isi juga diameter kawat.\n" \
        "5. Klik Generate.\n\n" \
        "Satuan: mm. Sumbu coil = +Z, alas di z = 0, hasil berupa grup\n" \
        "yang langsung terseleksi sehingga tinggal digeser dengan Move.\n\n" \
        "Mode Line: rantai edge helix (bisa dipakai Follow Me).\n" \
        "Mode 3D: tabung kawat nyata, ujung dipotong datar, tanpa boolean."
      )
    end
  end
end

# ----------------------------------------------------------------------
# Menu + toolbar
# ----------------------------------------------------------------------
unless file_loaded?(__FILE__)
  cmd = UI::Command.new('Buat Coil') { Chiisa::Coil.show_dialog }
  cmd.tooltip = 'Chiisa Coil: buat helix garis atau coil kawat 3D'
  cmd.status_bar_text = 'Generator helix garis dan coil kawat 3D (satuan mm).'
  cmd.menu_text = 'Buat Coil'

  test = UI::Command.new('Self Test') { Chiisa::Coil.self_test }
  test.status_bar_text = 'Uji generator tanpa menyisakan geometri di model.'

  help = UI::Command.new('Bantuan') { Chiisa::Coil.show_help }
  help.status_bar_text = 'Cara pakai Chiisa Coil.'

  icons = File.join(__dir__, 'icons')
  small = File.join(icons, 'coil24.png')
  large = File.join(icons, 'coil32.png')
  if File.exist?(small) && File.exist?(large)
    cmd.small_icon = small
    cmd.large_icon = large
  end

  menu = UI.menu('Extensions')
  sub = menu.add_submenu(Chiisa::Coil::PLUGIN_NAME)
  sub.add_item(cmd)
  sub.add_separator
  sub.add_item(test)
  sub.add_item(help)

  tb = UI::Toolbar.new(Chiisa::Coil::PLUGIN_NAME)
  tb.add_item(cmd)
  tb.restore

  file_loaded(__FILE__)
end
