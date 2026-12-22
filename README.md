# Chiisa Coil

Generator helix: garis helix (line) dan coil kawat 3D, satuan milimeter.

| Item | Isi |
| --- | --- |
| Versi | 0.1.0 |
| SketchUp | 2018+ |
| Paket | `dist/chiisa_coil_v0.1.0.rbz` |

## Fungsi

- Mode garis: helix sebagai polyline.
- Mode 3D: coil kawat dengan penampang bulat (sweep).
- Input Dm (pitch diameter), pitch p, jumlah lilitan N atau tinggi H, dan diameter kawat d.
- Turunan OD = Dm + d dan ID = Dm - d ditampilkan langsung di dialog.
- Sumbu coil +Z, alas di z = 0, hasil berupa grup yang langsung terseleksi.

## Cara pakai

1. Extensions > Chiisa Coil.
2. Pilih mode garis atau coil 3D.
3. Isi parameter, lalu Buat.

## Instalasi

1. Tutup SketchUp.
2. Extension Manager > Install Extension -> pilih `dist/chiisa_coil_v0.1.0.rbz`.
3. Atau salin manual: `chiisa_coil.rb` dan folder `chiisa_coil/` ke `%APPDATA%\SketchUp\SketchUp 20XX\SketchUp\Plugins\`.

## Struktur

```text
chiisa_coil.rb           # loader extension
chiisa_coil/          # modul plugin + ikon
_test/                     # uji headless (tanpa SketchUp)
dist/                      # riwayat rbz
```

## Catatan

- Kode dijaga kompatibel Ruby 2.2 supaya jalan di SketchUp 2018 ke atas.
- Tidak butuh SketchUp Pro - tanpa boolean.

## Lisensi

MIT, lihat [LICENSE](LICENSE). Bebas dipakai, diubah, dan dibagikan asal atribusi dipertahankan.

Plugin ini tidak resmi dan tidak berafiliasi dengan Trimble Inc. atau SketchUp. Merek dan data katalog yang disebut adalah milik pemiliknya masing-masing.
