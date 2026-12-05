# encoding: UTF-8
# Dialog satu layar untuk Chiisa Coil (UI::HtmlDialog).
#
# Kenapa HtmlDialog: field yang tidak relevan harus benar-benar mati
# (mis. diameter kawat hanya untuk mode 3D, jumlah lilitan vs tinggi axial
# saling mengunci) dan ada ringkasan hidup (OD, ID, panjang kawat, jumlah
# face) sebelum tombol Generate ditekan.

require 'json'

module Chiisa
  module Coil
    class Dialog
      SPEC = {
        :dialog_title    => 'Chiisa Coil',
        :preferences_key => 'ChiisaCoilDialog',
        :scrollable      => true,
        :resizable       => true,
        :width           => 400,
        :height          => 660
      }

      def self.options(list, selected)
        list.map do |n|
          sel = (n == selected) ? ' selected' : ''
          '<option value="' + n.to_s + '"' + sel + '>' + n.to_s + '</option>'
        end.join("\n")
      end

      def initialize(values)
        @values = values || {}
        @dialog = nil
      end

      def self.format_mm(v)
        format('%.3f', v.to_f)
      end

      def html
        v = @values
        three = v['three_d'].to_i == 1
        len_mode = (v['len_mode'].to_s == 'height') ? 'height' : 'turns'
        dm     = (v['dm'] || 20.0).to_f
        pitch  = (v['pitch'] || 5.0).to_f
        turns  = (v['turns'] || 10.0).to_f
        wire   = (v['wire'] || 3.0).to_f
        seg    = (v['seg'] || DEFAULT_SEG).to_i
        wseg   = (v['wseg'] || DEFAULT_WSEG).to_i
        left   = v['hand'].to_i == -1

        seg_sel  = self.class.options([12, 24, 36, 48, 72], seg)
        wseg_sel = self.class.options([8, 12, 16, 24, 36], wseg)

        t = HTML.dup
        t = t.gsub('__MODE__')     { three ? '3d' : 'line' }
        t = t.gsub('__LENMODE__')  { len_mode }
        t = t.gsub('__DM__')       { Dialog.format_mm(dm) }
        t = t.gsub('__PITCH__')    { Dialog.format_mm(pitch) }
        t = t.gsub('__TURNS__')    { Dialog.format_mm(turns) }
        t = t.gsub('__HEIGHT__')   { Dialog.format_mm(turns * pitch) }
        t = t.gsub('__WIRE__')     { Dialog.format_mm(wire) }
        t = t.gsub('__SEG__')      { seg_sel }
        t = t.gsub('__WSEG__')     { wseg_sel }
        t = t.gsub('__LEFTHAND__') { left ? ' checked' : '' }
        t
      end

      def show
        if @dialog && @dialog.visible?
          @dialog.bring_to_front
          return @dialog
        end

        @dialog = UI::HtmlDialog.new(SPEC)
        @dialog.set_html(html)

        @dialog.add_action_callback('generate') do |_ctx, payload|
          handle_generate(payload)
        end

        begin
          @dialog.center
        rescue StandardError
          nil
        end

        @dialog.show
        @dialog
      end

      def handle_generate(payload)
        req = nil
        begin
          req = JSON.parse(payload.to_s)
        rescue StandardError
          req = nil
        end

        if req.nil?
          say('gagal membaca setelan')
          return
        end

        three_d = req['mode'].to_s == '3d'
        dm      = req['dm'].to_f
        pitch   = req['pitch'].to_f
        seg     = req['seg'].to_i
        wseg    = req['wseg'].to_i
        wire    = three_d ? req['wire'].to_f : 0.0
        hand    = req['hand'].to_i < 0 ? -1 : 1

        turns = if req['len_mode'].to_s == 'height'
                  Helix.turns_from_height(req['height'].to_f, pitch)
                else
                  req['turns'].to_f
                end

        res = Coil.generate(
          :three_d => three_d, :dm => dm, :pitch => pitch,
          :turns => turns, :wire => wire, :seg => seg, :wseg => wseg,
          :hand => hand
        )

        if res.nil?
          say('gagal - lihat pesan error')
        else
          msg = 'jadi: ' + res[:label]
          unless res[:warnings].empty?
            msg += ' | ' + res[:warnings].join(' ')
          end
          say(msg)
        end
      end

      def say(text)
        d = @dialog
        return if d.nil?
        begin
          d.execute_script('window.onStatus(' + JSON.generate(text.to_s) + ')')
        rescue StandardError
          nil
        end
      end

      HTML = <<-HTML
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
  * { box-sizing: border-box; }
  body { font-family: "Segoe UI", Arial, sans-serif; background:#1e1f24;
         color:#e8e8ea; margin:0; padding:12px 14px 16px; font-size:13px; }
  h1 { font-size:15px; margin:0 0 8px; color:#ff8fb1; letter-spacing:.3px; }
  .tabs { display:flex; gap:6px; margin-bottom:10px; }
  .tab { flex:1; padding:7px 0; border:1px solid #3d404a; border-radius:6px;
         background:#25272e; color:#9fa2ac; font-size:12px; cursor:pointer;
         font-weight:600; letter-spacing:.3px; }
  .tab.on { background:#ff8fb1; border-color:#ff8fb1; color:#20141a; }
  label { display:block; margin:8px 0 3px; color:#b9bbc4; font-size:11px;
          text-transform:uppercase; letter-spacing:.4px; }
  input[type=number], select {
    width:100%; background:#2a2c33; color:#e8e8ea; border:1px solid #3d404a;
    border-radius:5px; padding:6px 8px; font-size:13px; }
  input:focus, select:focus { outline:none; border-color:#ff8fb1; }
  input:disabled { color:#6b6e77; background:#24262c; border-color:#33363e; }
  .row { display:flex; gap:10px; }
  .row > div { flex:1; }
  .radios { display:flex; gap:14px; margin:10px 0 2px; }
  .radios label { margin:0; text-transform:none; letter-spacing:0; font-size:12px;
                  color:#c9cbd3; display:flex; align-items:center; gap:6px; }
  .box { border:1px solid #33363e; border-radius:6px; padding:2px 10px 10px;
         margin-top:10px; }
  .box .cap { font-size:10px; color:#7f828c; text-transform:uppercase;
              letter-spacing:.5px; margin:7px 0 -2px; }
  .chk { display:flex; align-items:center; gap:7px; margin-top:9px; }
  .chk label { margin:0; text-transform:none; letter-spacing:0; font-size:12px;
               color:#c9cbd3; }
  #readout { margin-top:12px; padding:9px 10px; background:#191a1f;
             border:1px solid #2f323a; border-radius:6px; font-size:11.5px;
             line-height:1.55; color:#b9bbc4; min-height:96px; }
  #readout b { color:#e8e8ea; font-weight:600; }
  .warn { color:#ffb46b; }
  .err { color:#ff7b7b; }
  button.go { width:100%; margin-top:12px; padding:9px; border:none;
              border-radius:6px; background:#ff8fb1; color:#20141a;
              font-weight:700; font-size:13px; cursor:pointer;
              letter-spacing:.3px; }
  button.go:hover { background:#ffa6c1; }
  #status { margin-top:8px; font-size:11px; color:#7f828c; min-height:14px; }
  .hint { color:#6f727b; font-size:10px; margin-top:3px; line-height:1.4; }
</style>
</head>
<body>
  <h1>Chiisa Coil</h1>

  <div class="tabs">
    <button class="tab" id="tab-line">Line (helix)</button>
    <button class="tab" id="tab-3d">3D kawat</button>
  </div>

  <label>Diameter lilitan / pitch dia (mm)</label>
  <input id="dm" type="number" step="0.5" min="0.1" value="__DM__">
  <div class="hint">Diukur dari sumbu kawat ke sumbu kawat.</div>

  <label>Jarak antar pitch (mm)</label>
  <input id="pitch" type="number" step="0.5" min="0.01" value="__PITCH__">

  <div class="radios">
    <label><input type="radio" name="len" id="len-turns" value="turns"> Jumlah lilitan</label>
    <label><input type="radio" name="len" id="len-height" value="height"> Tinggi axial</label>
  </div>

  <div class="row">
    <div>
      <label>Lilitan</label>
      <input id="turns" type="number" step="0.5" min="0.25" value="__TURNS__">
    </div>
    <div>
      <label>Tinggi (mm)</label>
      <input id="height" type="number" step="1" min="0.1" value="__HEIGHT__">
    </div>
  </div>

  <div id="box3d">
    <div class="cap">Kawat</div>
    <label>Diameter kawat (mm)</label>
    <input id="wire" type="number" step="0.1" min="0.1" value="__WIRE__">
  </div>

  <div class="box">
    <div class="cap">Kerapatan</div>
    <div class="row">
      <div>
        <label>Segmen / putaran</label>
        <select id="seg">__SEG__</select>
      </div>
      <div id="wsegbox">
        <label>Segmen kawat</label>
        <select id="wseg">__WSEG__</select>
      </div>
    </div>
    <div class="chk">
      <input id="left" type="checkbox"__LEFTHAND__>
      <label for="left">Putar kiri (left hand)</label>
    </div>
  </div>

  <div id="readout"></div>

  <button class="go" id="go">Generate</button>
  <div id="status"></div>

<script>
  var mode = '__MODE__';
  var lenMode = '__LENMODE__';

  function $(id) { return document.getElementById(id); }

  function num(id) {
    var v = parseFloat($(id).value);
    return isFinite(v) ? v : 0;
  }

  function fix(v, dec) {
    var m = Math.pow(10, dec);
    return (Math.round(v * m) / m).toString();
  }

  function setMode(m) {
    mode = m;
    var three = (m === '3d');
    $('tab-line').className = three ? 'tab' : 'tab on';
    $('tab-3d').className = three ? 'tab on' : 'tab';
    $('box3d').style.display = three ? 'block' : 'none';
    $('wsegbox').style.display = three ? 'block' : 'none';
    paint();
  }

  function setLenMode(m) {
    lenMode = m;
    $('len-turns').checked = (m === 'turns');
    $('len-height').checked = (m === 'height');
    $('turns').disabled = (m === 'height');
    $('height').disabled = (m === 'turns');
    paint();
  }

  function calc() {
    var three = (mode === '3d');
    var dm = num('dm');
    var p = num('pitch');
    var turns = (lenMode === 'height') ? (p > 0 ? num('height') / p : 0) : num('turns');
    var h = turns * p;
    var r = dm / 2;
    var L = Math.sqrt(h * h + Math.pow(2 * Math.PI * r * turns, 2));
    var seg = parseInt($('seg').value, 10);
    var wseg = parseInt($('wseg').value, 10);
    var wire = three ? num('wire') : 0;
    var ang = (dm > 0) ? Math.atan2(p, 2 * Math.PI * r) * 180 / Math.PI : 0;
    var steps = Math.round(turns * seg);
    var edges = steps;
    var faces = three ? (steps * wseg + 2) : 0;

    return { three: three, dm: dm, p: p, turns: turns, h: h, r: r, L: L,
             seg: seg, wseg: wseg, wire: wire, ang: ang,
             edges: edges, faces: faces };
  }

  function paint() {
    var c = calc();
    var errs = [];
    var warns = [];

    if (c.dm <= 0) errs.push('diameter lilitan harus > 0');
    if (c.p <= 0) errs.push('jarak pitch harus > 0');
    if (c.turns < 0.25) errs.push('lilitan minimal 0,25');

    if (c.three) {
      if (c.wire <= 0) errs.push('diameter kawat harus > 0');
      if (c.wire >= c.dm) errs.push('diameter kawat harus < diameter lilitan');
      if (c.p > 0 && c.wire > 0 && c.p <= c.wire) {
        warns.push('pitch <= diameter kawat: lilitan menempel');
      }
      if (c.faces > 200000) errs.push('terlalu berat: ' + c.faces + ' face');
    }

    // sinkronkan field yang dikunci
    if (lenMode === 'turns') {
      $('height').value = fix(c.h, 3);
    } else {
      $('turns').value = fix(c.turns, 3);
    }

    var html = '';
    if (c.three) {
      html += '<b>OD</b> ' + fix(c.dm + c.wire, 2) + ' mm &nbsp; <b>ID</b> ' +
              fix(c.dm - c.wire, 2) + ' mm<br>';
    }
    html += '<b>Tinggi axial</b> ' + fix(c.h, 2) + ' mm &nbsp; (' +
            fix(c.turns, 3) + ' lilitan)<br>';
    html += '<b>Panjang kawat</b> ' + fix(c.L, 2) + ' mm<br>';
    html += '<b>Sudut pitch</b> ' + fix(c.ang, 2) + ' deg<br>';
    if (c.three) {
      html += '<b>Perkiraan</b> ' + c.faces + ' face';
    } else {
      html += '<b>Perkiraan</b> ' + c.edges + ' edge';
    }

    if (errs.length) {
      html += '<div class="err">' + errs.join('<br>') + '</div>';
    }
    if (warns.length) {
      html += '<div class="warn">' + warns.join('<br>') + '</div>';
    }
    $('readout').innerHTML = html;
    $('go').disabled = (errs.length > 0);
    $('go').style.opacity = (errs.length > 0) ? 0.45 : 1;
  }

  $('tab-line').addEventListener('click', function () { setMode('line'); });
  $('tab-3d').addEventListener('click', function () { setMode('3d'); });
  $('len-turns').addEventListener('change', function () { setLenMode('turns'); });
  $('len-height').addEventListener('change', function () { setLenMode('height'); });

  var inputs = ['dm', 'pitch', 'wire', 'seg', 'wseg'];
  for (var i = 0; i < inputs.length; i++) {
    $(inputs[i]).addEventListener('input', paint);
    $(inputs[i]).addEventListener('change', paint);
  }
  $('turns').addEventListener('input', paint);
  $('height').addEventListener('input', paint);

  $('go').addEventListener('click', function () {
    var c = calc();
    var payload = {
      mode: c.three ? '3d' : 'line',
      len_mode: lenMode,
      dm: c.dm, pitch: c.p,
      turns: (lenMode === 'turns') ? num('turns') : c.turns,
      height: (lenMode === 'height') ? num('height') : c.h,
      wire: c.wire, seg: c.seg, wseg: c.wseg,
      hand: $('left').checked ? -1 : 1
    };
    $('status').textContent = 'membuat...';
    sketchup.generate(JSON.stringify(payload));
  });

  window.onStatus = function (t) { $('status').textContent = t; };

  setMode(mode);
  setLenMode(lenMode);
</script>
</body>
</html>
      HTML
    end

    module_function

    def show_dialog
      Dialog.new(Coil.last_settings).show
    end
  end
end
