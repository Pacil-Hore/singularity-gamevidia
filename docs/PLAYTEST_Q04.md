# Singularity — Panduan Playtest (`Q-04`)

## Tujuan

Q-04 lulus kalau minimal 3 tester eksternal menamatkan sesi dan kita bisa menjawab tiga pertanyaan ini dari catatan mereka:

1. **Penemuan pola tanpa spoiler (E-14):** apakah tester menemukan sendiri bentuk pola (2x2, garis 3, bentuk T) dan rune spell, tanpa diberi tahu bentuknya?
2. **Kejelasan tutorial:** apakah Tutorial (satu tutorial bertahap dari tombol Tutorial di Title Screen) cukup untuk mulai bermain tanpa bantuan fasilitator?
3. **Balance ink (Q-03):** apakah ink terasa sebagai batasan sampai Stage 5, tidak kebanyakan dan tidak macet?

Uji build terbaru dari `main` (setelah Q-03 di-merge) atau preview PR yang sedang diuji.

## Untuk fasilitator

Tugas fasilitator adalah mengamati dan mencatat, bukan mengajari. Satu sesi sekitar 30–45 menit per tester.

**Persiapan**

- [ ] Buka link build di browser desktop (Chrome/Edge), pastikan game sampai Title Screen.
- [ ] Siapkan rekaman layar kalau tester setuju (OBS atau rekaman bawaan OS).
- [ ] Siapkan Lembar observasi di bawah, satu salinan per tester.
- [ ] Pilih tester yang belum pernah melihat game ini dan belum membaca dokumen desain.

**Aturan selama sesi**

- Jangan menyebut atau menggambar bentuk pola dan rune (2x2, garis 3, T, plus, X, kotak). Ini inti uji E-14.
- Jangan menjelaskan kontrol di luar yang tertulis di bagian Untuk tester.
- Minta tester berpikir keras ("think aloud"): ucapkan apa yang sedang dicoba dan kenapa.
- Kalau tester macet lebih dari 2 menit, beri petunjuk paling kecil ("coba lihat lagi teks tutorialnya"), lalu catat sebagai *bantuan*.
- Kalau ada bug, jangan perbaiki atau jelaskan; catat waktu dan apa yang terjadi.

**Yang dicatat**

Momen tester pertama kali membentuk pola atau rune, setiap kali bingung atau bertanya, ink di layar saat masuk tiap stage, dan stage tempat tester kalah atau berhenti.

## Untuk tester

> Bagian ini boleh dibagikan ke tester. Bagian lain jangan, karena menyebut bentuk pola.

Mainkan dari Title Screen: tekan Tutorial dan ikuti langkahnya sampai selesai, lalu kembali ke Title Screen dan tekan Play untuk Stage 1 sampai sejauh yang kamu bisa. Tidak ada jawaban benar atau salah; kami menguji game-nya, bukan kamu.

**Link build:** https://verdant-rolypoly-a63b2b.netlify.app (atau link preview PR dari fasilitator). Pakai browser desktop, mouse, dan keyboard.

| Tombol | Fungsi |
| --- | --- |
| W A S D | Gerak |
| 1 / 2 / 3 (atau klik slider mode di kiri atas) | Mode jalan / gambar / hapus |
| Jalan di mode gambar/hapus | Mengisi/menghapus piksel petak yang dilewati (pakai ink) |
| Tahan Spasi sambil jalan | Menggambar sementara dari mode jalan |
| Tahan Shift sambil jalan | Menghapus sementara dari mode jalan |
| M | Gambar cermin (mirror) nyala/mati |
| Enter | Deploy army |
| L | Lasso |
| T | Tether |
| P atau klik kanan | Buka/tutup zona spell (saat battle) |
| Klik kiri (tahan, seret) | Menggambar di zona spell |
| E | Interaksi; di dekat army: buka/tutup panel info army (edit/recycle) |
| G | Tampilkan grid |
| Roda mouse atau = / - | Zoom |
| Klik tengah (tahan) | Geser kamera |

Selama main, ceritakan dengan suara apa yang sedang kamu coba. Setelah selesai, isi Kuesioner di bawah.

## Lembar observasi

Satu baris per momen penting. Salin tabel ini untuk tiap tester; isi menit sejak sesi mulai.

Tester: ____ · Pengalaman game strategi (rendah / sedang / tinggi): ____

| Menit | Stage / tutorial | Apa yang terjadi | Bantuan? (ya/tidak) |
| --- | --- | --- | --- |
|  | Tutorial (gerak, gambar, deploy) |  |  |
|  | Tutorial (lasso, Guardian, Medic, tether) |  |  |
|  | Tutorial (wave, rune, shop) |  |  |
|  | Stage 1 |  |  |
|  |  |  |  |

**Checklist penemuan (E-14)** — centang saat tester membentuknya tanpa diberi tahu, tulis menitnya:

- [ ] Pola buff pertama terbentuk (menit: __)
- [ ] Tester sadar bentuk gambar memengaruhi kekuatan army (menit: __)
- [ ] Rune spell pertama berhasil di-cast (menit: __)
- [ ] Rune kedua yang berbeda berhasil di-cast (menit: __)

**Ink saat masuk stage:** S1 __ · S2 __ · S3 __ · S4 __ · S5 __

**Berhenti / kalah di:** ____

## Kuesioner pasca-sesi

Diisi tester setelah bermain, sekitar 5 menit. Skala 1 = sangat tidak setuju, 5 = sangat setuju.

| Pernyataan | 1–5 |
| --- | --- |
| Tutorial membuat saya paham cara menggambar dan deploy army. |  |
| Saya tahu apa yang harus dilakukan di Stage 1 tanpa bertanya. |  |
| Saya menemukan sendiri bahwa bentuk tertentu memberi efek khusus. |  |
| Menemukan bentuk-bentuk itu terasa memuaskan. |  |
| Ink terasa cukup, tapi tetap harus saya hemat. |  |
| Saya ingin main lagi atau lanjut ke stage berikutnya. |  |

**Pertanyaan terbuka**

1. Bentuk atau rune apa saja yang kamu temukan? Gambarkan atau jelaskan.
2. Bagian mana yang paling membingungkan?
3. Kapan kamu merasa ink terlalu banyak atau terlalu sedikit?
4. Kalau boleh mengubah satu hal, apa itu?

## Rekap dan kriteria lulus

Isi satu baris per tester setelah sesi. Q-04 dianggap lulus kalau ada 3 tester atau lebih dan ketiga kriteria di bawah terpenuhi.

| Tester | Tanggal | Tutorial tanpa bantuan? | Pola/rune ditemukan sendiri | Ink terasa (kurang / pas / berlebih) | Stage terakhir | Bug |
| --- | --- | --- | --- | --- | --- | --- |
| 1 |  |  |  |  |  |  |
| 2 |  |  |  |  |  |  |
| 3 |  |  |  |  |  |  |

**Kriteria lulus**

- [ ] Minimal 2 dari 3 tester menyelesaikan Tutorial tanpa bantuan.
- [ ] Minimal 2 dari 3 tester menemukan sendiri setidaknya satu pola buff dan satu rune.
- [ ] Tidak ada tester yang menilai ink "berlebih" di Stage 3 ke atas, dan tidak ada yang macet karena kehabisan ink.

Temuan yang gagal kriteria jadi tiket baru (balance kembali ke Q-03, tutorial ke tiket tutorial). Bug dicatat dengan menit dan stage.
