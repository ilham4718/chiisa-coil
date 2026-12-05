# encoding: UTF-8
# Uji jalur main.rb + dialog.rb memakai stub API SketchUp.
# Jalankan: ruby -I _test/stub_lib _test/test_main.rb
#
# Yang diperiksa: menu terdaftar, generate mode garis & 3D, penolakan
# input tidak wajar, pembentukan HTML dialog, callback generate, dan
# self test bawaan plugin.

require 'json'

$LOAD_PATH.unshift File.expand_path('stub_lib', __dir__)

require 'sketchup.rb'   # -> stub
load File.expand_path(File.join(__dir__, '..', 'chiisa_coil', 'main.rb'))

C = Chiisa::Coil

$pass = 0
$fail = 0

def cek(name, ok, detail = '')
  if ok
    $pass += 1
    puts format('PASS  %-44s %s', name, detail)
  else
    $fail += 1
    puts format('GAGAL %-44s %s', name, detail)
  end
  ok
end

def mm(inch)
  inch * 25.4
end

puts '--- pemuatan ---'
cek('versi', C::VERSION == '0.1.0', C::VERSION)
cek('menu Extensions terdaftar', UI.menu.items.is_a?(Array), '')
sub = UI.menu.items.find { |i| i.is_a?(Array) && i[0] == 'Chiisa Coil' }
cek('submenu Chiisa Coil ada', !sub.nil?, '')
cek('submenu berisi 4 item', sub && sub[1].items.length == 4,
    sub ? sub[1].items.length.to_s : '-')

puts ''
puts '--- coil garis ---'
res = C.generate(:three_d => false, :dm => 20.0, :pitch => 5.0,
                 :turns => 10.0, :seg => 24)
g = res ? res[:group] : nil
cek('generate berhasil', !g.nil?, '')
if g
  edges = g.entities.grep(Sketchup::Edge)
  bb = g.bounds
  cek('jumlah edge = N x seg', edges.length == 240, edges.length.to_s)
  cek('tinggi = H', (mm(bb.height) - 50.0).abs < 0.01, format('%.2f mm', mm(bb.height)))
  cek('lebar = Dm', (mm(bb.width) - 20.0).abs < 0.01, format('%.2f mm', mm(bb.width)))
  cek('nama grup', g.name.start_with?('Coil D20 p5 N10'), g.name)
  cek('parameter tersimpan di grup',
      g.get_attribute('chiisa_coil', 'params')['turns'] == 10.0, '')
  cek('tidak ada face di mode garis',
      g.entities.grep(Sketchup::Face).empty?, '')
end

puts ''
puts '--- coil 3D ---'
res = C.generate(:three_d => true, :dm => 20.0, :pitch => 5.0, :turns => 10.0,
                 :wire => 3.0, :seg => 24, :wseg => 12)
g3 = res ? res[:group] : nil
cek('generate 3D berhasil', !g3.nil?, '')
if g3
  faces = g3.entities.grep(Sketchup::Face)
  edges = g3.entities.grep(Sketchup::Edge)
  bb = g3.bounds
  cek('jumlah face = steps x wseg + 2', faces.length == 2882, faces.length.to_s)
  cek('grup solid (manifold)', g3.manifold?, edges.length.to_s + ' edge')
  cek('lebar = Dm + d', (mm(bb.width) - 23.0).abs < 0.5, format('%.2f mm', mm(bb.width)))
  cek('tinggi antara H dan H+d',
      mm(bb.height) > 50.0 && mm(bb.height) < 53.0, format('%.2f mm', mm(bb.height)))
  cek('dinding kawat dihaluskan',
      edges.count { |e| e.smooth && e.soft } == edges.length - 24,
      edges.length.to_s + ' edge')
  cek('hanya bibir kedua tutup yang tajam',
      edges.count { |e| !e.smooth } == 24,
      edges.count { |e| !e.smooth }.to_s + ' edge tajam')
  cek('nama grup 3D', g3.name.start_with?('Coil3D D20 d3 p5 N10'), g3.name)
  cek('warning pitch <= d tidak muncul', res[:warnings].empty?, '')
end

puts ''
puts '--- input tidak wajar ---'
before = UI::MESSAGEBOX.length
bad = C.generate(:three_d => true, :dm => 4.0, :pitch => 5.0, :turns => 5.0,
                 :wire => 4.0, :seg => 24, :wseg => 12)
cek('kawat >= Dm ditolak', bad.nil?, '')
cek('alasan ditampilkan',
    UI::MESSAGEBOX.length > before &&
    UI::MESSAGEBOX.last.include?('lebih kecil dari diameter lilitan'), '')

bad = C.generate(:three_d => false, :dm => 20.0, :pitch => 5.0, :turns => 0.1,
                 :seg => 24)
cek('lilitan < 0,25 ditolak', bad.nil?, '')

puts ''
puts '--- putar kiri ---'
res = C.generate(:three_d => false, :dm => 20.0, :pitch => 5.0, :turns => 2.0,
                 :seg => 12, :hand => -1)
gl = res ? res[:group] : nil
if gl
  pts = gl.entities.store.points
  cek('lilitan kedua ke arah -Y', pts[1].y < 0.0, format('y %.4f', pts[1].y))
else
  cek('generate putar kiri', false, 'gagal')
end

puts ''
puts '--- dialog ---'
d = C::Dialog.new({})
html = d.html
tokens = %w[__MODE__ __LENMODE__ __DM__ __PITCH__ __TURNS__ __HEIGHT__
            __WIRE__ __SEG__ __WSEG__ __LEFTHAND__]
left = tokens.select { |t| html.include?(t) }
cek('semua placeholder terganti', left.empty?, left.join(','))
cek('html memanggil sketchup.generate', html.include?('sketchup.generate'), '')
cek('html punya field inti',
    %w[id="dm" id="pitch" id="turns" id="height" id="wire" id="seg"].all? { |s| html.include?(s) }, '')
cek('html punya readout & tombol', html.include?('id="readout"') && html.include?('id="go"'), '')
cek('default segmen 24', html.include?('value="24" selected'), '')
cek('default kawat 12', html.include?('value="12" selected'), '')

# setelan tersimpan dipakai ulang saat dialog dibuka lagi
last = C.last_settings
cek('setelan terakhir tersimpan', last['dm'].to_f == 20.0, last.inspect[0, 60])
html2 = C::Dialog.new(last).html
cek('dialog mengingat diameter', html2.include?('value="20.000"'), '')

# callback generate dari dialog
fake = UI::HtmlDialog.new
d.instance_variable_set(:@dialog, fake)
payload = JSON.generate('mode' => '3d', 'len_mode' => 'height',
                        'dm' => 20.0, 'pitch' => 5.0, 'height' => 40.0,
                        'turns' => 0.0, 'wire' => 2.0, 'seg' => 24,
                        'wseg' => 12, 'hand' => 1)
d.handle_generate(payload)
cek('callback generate jalan', fake.scripts.length == 1, fake.scripts.inspect[0, 40])
cek('tinggi 40 / pitch 5 -> 8 lilitan',
    fake.scripts.last.include?('N8'), fake.scripts.last[0, 90])

payload = JSON.generate('mode' => '3d', 'len_mode' => 'height',
                        'dm' => 4.0, 'pitch' => 5.0, 'height' => 40.0,
                        'wire' => 4.0, 'seg' => 24, 'wseg' => 12, 'hand' => 1)
d.handle_generate(payload)
cek('dialog melaporkan gagal', fake.scripts.last.include?('gagal'),
    fake.scripts.last[0, 60])

d.handle_generate('bukan json')
cek('payload rusak tidak meledak', fake.scripts.last.include?('gagal'), '')

puts ''
puts '--- self test bawaan plugin ---'
idx = UI::MESSAGEBOX.length
ok = C.self_test
report = UI::MESSAGEBOX[idx] || ''
puts report.split("\n").map { |l| '      ' + l }.join("\n")
cek('self test lulus', ok == true, '')
cek('self test melaporkan SEMUA OK', report.include?('SEMUA OK'), '')
cek('self test tidak meninggalkan error', !report.include?('ERROR'), '')
cek('self test tidak ada baris GAGAL',
    report.split("\n").none? { |l| l.include?('GAGAL') }, '')

puts ''
puts format('TOTAL %d PASS, %d GAGAL', $pass, $fail)
exit($fail.zero? ? 0 : 1)
