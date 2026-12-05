Chiisa Coil v0.1.0
==================

Generator helix untuk SketchUp: garis helix (line) dan coil kawat 3D.
Satuan input milimeter. Sumbu coil = +Z, alas coil di z = 0, hasil
berupa GRUP (bukan komponen) yang langsung terseleksi.

Menu: Extensions > Chiisa Coil


1. PARAMETER
------------
Diameter lilitan (Dm)   diameter dari sumbu kawat ke sumbu kawat
                        (istilah pegas: pitch diameter / mean diameter)
Jarak antar pitch (p)   kenaikan axial per satu putaran penuh
Jumlah lilitan (N)      boleh pecahan, minimal 0,25
Tinggi axial (H)        H = N x p, bisa dipakai sebagai input pengganti N
Diameter kawat (d)      hanya mode 3D

Turunan yang ditampilkan di dialog:
  OD        = Dm + d
  ID        = Dm - d
  panjang kawat (L) = akar(H^2 + (2.pi.R.N)^2),  R = Dm / 2
  sudut pitch = atan(p / (2.pi.R))
  radius kelengkungan = (R^2 + c^2) / R,  c = p / (2.pi)


2. DUA MODE
-----------
Line  : rantai edge helix. Jumlah edge = N x segmen per putaran.
        Bisa dipakai Follow Me kalau mau bikin coil sendiri.
3D    : tabung kawat nyata. Jumlah face = (N x segmen) x segmen kawat + 2.
        Penampang bulat, ujung dipotong datar tegak lurus arah kawat.
        Dinding dihaluskan, bibir tutup dibuat tajam.

Semua geometri dibangun lewat Geom::PolygonMesh, tanpa operasi boolean,
jadi tidak butuh SketchUp Pro.


3. CARA PAKAI
-------------
1. Extensions > Chiisa Coil > Buat Coil.
2. Pilih tab "Line" atau "3D kawat".
3. Isi diameter lilitan dan jarak antar pitch.
4. Pilih sumber panjang: "Jumlah lilitan" atau "Tinggi axial".
   Field yang tidak dipakai otomatis mati dan menampilkan hasil hitung.
5. Mode 3D: isi diameter kawat.
6. Atur kerapatan (segmen per putaran, segmen kawat) kalau perlu.
7. Generate. Grup baru terseleksi, tinggal digeser dengan Move.

Dialog mengingat setelan terakhir per model (tersimpan di atribut model).


4. PENGAMAN
-----------
Ditolak (tidak dibuat):
  - diameter lilitan <= 0, jarak pitch <= 0
  - lilitan < 0,25
  - diameter kawat >= diameter lilitan (kawat menembus sumbu)
  - kawat lebih tebal dari radius kelengkungan helix
  - perkiraan face > 200.000

Diberi peringatan (tetap boleh dibuat):
  - jarak pitch <= diameter kawat: lilitan saling menempel/menumpuk


5. BATAS
--------
- Ujung kawat dipotong datar, belum ground end / closed end ala pegas
  produksi.
- Helix hanya planar (sumbu lurus), belum tapered atau conical spring.
- Edge helix adalah polyline, bukan kurva analitik. Naikkan segmen per
  putaran kalau butuh lebih halus.
- Mode garis tidak menghasilkan face, jadi tidak bisa langsung dihitung
  volumenya.


6. BERKAS
---------
chiisa_coil.rb            loader extension
chiisa_coil/main.rb       menu, generate, self test, penyimpanan setelan
chiisa_coil/helix.rb      matematika helix (tanpa API SketchUp)
chiisa_coil/sweep.rb      mesh tabung kawat + frame parallel transport
chiisa_coil/dialog.rb     dialog HtmlDialog satu layar
chiisa_coil/icons/        ikon toolbar 24 & 32 px
_test/                    uji headless (tidak ikut dipasang)

Gaya bahasa dijaga kompatibel Ruby 2.2 supaya jalan di SketchUp 2018,
2020, dan 2025.


7. UJI
------
Self Test di menu (tanpa menyisakan geometri):
  Extensions > Chiisa Coil > Self Test

Headless dengan Ruby biasa (tanpa SketchUp):
  ruby _test/test_coil.rb                         64 uji matematika + mesh
  ruby -I _test/stub_lib _test/test_main.rb       41 uji main + dialog

Uji headless memakai stub API SketchUp (_test/sketchup_stub.rb), jadi
tidak membuktikan tampilan dialog di SketchUp. Yang sudah terbukti:
syntax Ruby, matematika helix, kerapatan mesh (tertutup, volume dalam
batas faset..bulat, tutup planar, semua vertex berjarak r dari
centerline), jumlah edge/face, dan ukuran bounding box.
