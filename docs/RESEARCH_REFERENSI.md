# Singularity — Riset game referensi (`Q-08`)

## Tujuan

Masukan playtest Desember 2026 meminta progression yang lebih terasa, kalah yang tidak terlalu menghukum, build path berwarna, dan hierarki unit dasar → evolusi. Dokumen ini merangkum game yang punya sistem serupa, apa yang bisa diambil, dan apa yang dihindari. Isinya acuan desain untuk tiket P-01 sampai P-05, R-08, dan R-09. Ini bukan spesifikasi.

Catatan sumber: angka dari wiki penggemar dan panduan pihak ketiga bisa berbeda antar-versi game. Yang diambil di sini adalah polanya, bukan angkanya. Angka Singularity tetap disimpan di `GameBalance` dan `*Def`.

## Ringkasan per game

| Game | Sistem yang relevan | Ambil | Hindari |
| --- | --- | --- | --- |
| **Dead Cells** | Tiga stat berwarna (Brutality merah, Tactics ungu, Survival hijau). Scroll menaikkan satu warna, dan item berwarna itu ikut kuat. | Warna sebagai bahasa visual build path. Level path naik saat membeli item berwarna (P-03). Item dua warna sebagai jalan tengah. | Menyebar poin ke tiga warna dibuat terasa lemah. Hukuman ini harus jelas di UI, jangan sampai pemain merasa dijebak. |
| **Magic Chess / auto-chess** (Dota Auto Chess, Might & Magic: Chess Royale) | Pemain punya HP run. Kalah ronde mengurangi HP, tapi permainan lanjut. Emas tiap ronde, ditambah bunga dari tabungan. | Kalah = kehilangan nyawa dan lebih sedikit ink, lalu lanjut (P-01). Bunga ink (sudah ada di catatan desain Utandra) sebagai insentif menabung. Reroll shop berbayar (B-19). | Ekonomi yang terlalu bergantung pada bunga membuat pemain menimbun dan tidak membeli. |
| **Bannerlings** | Mengoleksi unit, menggabungkan unit sejenis jadi versi lebih kuat, memasang emblem. | Evolusi unit sebagai hadiah karena setia pada satu path (R-09). | Penggabungan butuh unit duplikat. Itu tidak cocok karena army Singularity digambar, bukan dikoleksi. |
| **Tombstone Tactics** | Unit adalah "kerangka" archetype. Kekuatannya datang dari item dan upgrade. | Cocok dengan Singularity: role adalah archetype, gambar dan buff adalah item. Base unit baru cukup berupa `RoleDef` baru (R-08). | Terlalu banyak slot item membuat UI shop penuh. |
| **ShapeHero Factory** | Menggambar bentuk sihir untuk memunculkan hero. Struktur roguelite node-tree. | Bukti bahwa "bentuk = kekuatan" bisa jadi inti game. Peta node antar-stage bisa dipertimbangkan nanti. | Jangan meniru tampilan atau bentuk spesifiknya. Pola dan rune Singularity tetap desain sendiri. |

## Prinsip yang diturunkan

1. **Kalah boleh, tapi ada harganya.** Nyawa run ditambah ink yang terbawa lebih sedikit (P-01). Pemain tetap maju, dan Game Over hanya saat nyawa habis.
2. **Musuh tumbuh bersama pemain.** Pengali HP dan ATK per stage (P-02). Ke depan pengali bisa mengikuti level path pemain supaya build yang kuat tetap ditantang.
3. **Warna = komitmen.** Tiga path berwarna sama dengan tiga keluarga role. Shop lebih sering menawarkan warna path terkuat supaya pemain terdorong setia. Modifier musuh per stage memaksa pemain beradaptasi (P-03).
4. **Progres harus terlihat.** Buff dan level path terbawa antar-stage (P-04). Evolusi unit adalah tonggak yang jelas (R-09).
5. **Shop adalah tempat keputusan.** Rune dibeli (B-20), tawaran bisa di-refresh dengan ink (B-19), dan tiap kartu menjelaskan cara kerjanya (L-09).

## Pertanyaan terbuka untuk tim

- Roster base unit final per path (usulan: Lancer, Bulwark, Inker/Hexer).
- Apakah Retry setelah kalah tetap ada? Sekarang Retry memberi ink awal stage penuh, jadi lebih murah daripada Continue.
- Bunga ink: perlu dibuat atau cukup refresh shop?

## Sumber

- Dead Cells, sistem stat dan warna: https://deadcells.fandom.com/wiki/Stats dan https://webpages.charlotte.edu/aatkin26/DeadCells/howto.html
- Might & Magic: Chess Royale, HP dan ronde: https://www.pcgamer.com/how-to-play-might-magic-chess-royale
- Dota Auto Chess, emas dan bunga: https://www.gamepressure.com/dota-auto-chess/how-to-earn-gold/zdbd4c
- ShapeHero Factory: https://www.pcgamer.com/games/strategy/draw-magic-shapes-to-create-heroes-in-this-combination-of-tower-defense-and-factory-builder/
- Bannerlings: https://www.crazygames.com/game/bannerlings
- Tombstone Tactics: https://sunderpathgames.itch.io/tombstone-tactics
