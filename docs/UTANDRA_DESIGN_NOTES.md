# Catatan Desain & Eksperimen Gameplay — Branch `utandra`

Dokumen ini mencatat arah desain, perbaikan aktif yang sudah diimplementasikan di branch `utandra`, serta ide pengembangan lanjutan untuk *Singularity — Back to Basics Battler*.

---

## 1. Filosofi Desain

Karena game ini sengaja memakai aset visual yang sangat minimal (1-bit / bentuk geometris di atas kertas vellum), kekuatan utamanya harus datang dari **mekanik yang aktif, terasa, dan langsung terbaca di layar**:

1. **Jangan biarkan player diam menonton saat Battle.** Menggambar tetap menjadi *core verb* utama di Prep **dan** di tengah Battle — bukan berhenti pasif menunggu army bertarung sendiri.
2. **Visible & Tactile First (Pelajaran dari *Balatro*, *Into the Breach*, *Okami*, *Backpack Battles*):**
   * *Balatro* bikin ketagihan bukan karena rumus di balik layar, tapi karena **semua pemicu combo terlihat jelas di meja kartu**.
   * Hindari mekanik statistik tersembunyi yang cuma mengubah angka di belakang layar tanpa perubahan visual yang jelas bagi player.
   * Mulai dari **inti yang simpel dan mudah dipahami dalam 10 detik**, baru tambahkan variasi yang dampaknya langsung kelihatan di arena.

---

## 2. Yang Sudah Diimplementasikan di Branch `utandra`

### A. Visual Battle Rune System (Fokus Aksi Saat Battle)
Menggambar Rune sekarang dijadikan mekanik aktif utama di tengah pertempuran:

* **Visual Rune Bar (`scripts/ui/rune_bar_panel.gd`):**
  * Muncul otomatis di bagian bawah layar saat fase `BATTLE`.
  * Menampilkan **diagram pixel-art asli** untuk keempat Rune beserta status **Ready** / hitung mundur cooldown.
  * Kartu Rune otomatis menyala **hijau (`MATCH!`)** secara real-time begitu bentuk gambar di grid 5×5 cocok.
* **4 Rune Inti (Gratis Ink, Cooldown-Gated):**
  * > **Update (integrasi ke main):** dikembalikan ke desain — setiap piksel rune memakai `1 Ink` (`GameBalance.ink_per_pixel`), dikembalikan saat grid dibatalkan / piksel dihapus, dan terpakai saat cast. Cooldown tetap berlaku.
  * Rune tidak lagi menguras Ink permanen (agar player bebas berkreasi dan aktif cast sepanjang wave tanpa takut bangkrut untuk beli army/buff).
  * **`+` Heal (`data/spells/plus_heal.tres`):** Memulihkan `25 HP` army & player di area radius `128px`.
  * **`Z` Haste (`data/spells/bolt_speed.tres`):** Memberi `+45%` gerak **dan mempercepat interval serangan army** selama `4.5s`, lengkap dengan aura cincin biru (`ArmyEntity._draw()`).
  * **`■` Wall 2×2 (`data/spells/box_barricade.tres`, `data/patterns/spell_box.tres`):** Disederhanakan dari ring 8-pixel menjadi kotak padat `2×2` supaya cepat digambar untuk menahan laju musuh.
  * **`X` Ink Blast (`data/spells/x_blast.tres`, `data/patterns/spell_blast.tres`):** Rune ofensif baru — memicu ledakan AoE `15 dmg`, mendorong musuh (*knockback*), dan memberi **Stun `1.3s`** (ditandai bintang kuning berputar di atas kepala musuh) + hit-stop & screen shake.
* **Kontrol Halus (Keyboard & Mouse):**
  * Tekan **`P`** atau **Klik Kanan** saat Battle untuk buka/tutup grid Spell Zone `5×5`.
  * Gambar Rune bisa lewat **WASD** sambil jalan **ataupun langsung Klik Kiri / Drag** pada tile grid `5×5`.
  * Tekan **`Enter`** untuk cast begitu bentuk `READY`.

### B. Polish Core Gameplay & Visual (`b48a773` + lanjutan)
* **Lasso (`L`) & Air-Hockey Slam:** Lempar army dengan momentum tinggi menabrak musuh untuk damage + knockback + VFX burst.
* **Tether (`T`):** Menghubungkan Guardian/Medic dengan Striker.
* **Gaya Visual 1-Bit *Architectural Ink on Vellum*:** Shading kontras kertas & tinta, bayangan lembut, mata pixel hidup pada army & enemy, Gold Enemy countdown timer bar, trauma camera shake, hit-stop, serta TitleScreen beranimasi.
* **Perbaikan HUD `Next Wave` (`scripts/ui/wave_intel_panel.gd`, `scripts/hud.gd`):**
  * Z-order diperbaiki supaya tidak menimpa Dialog / Shop / Pause.
  * Tambah tombol minimize **`x` / `+`** + shortcut **`I`**, ukuran ringkas, dan otomatis tersembunyi saat modal/shop terbuka.

### C. Ringkasan Kontrol Singkat
| Fase | Input | Aksi |
| :--- | :--- | :--- |
| Prep / Inter-Wave | `WASD` / `Shift` | Jalan / Auto-walk |
| Prep / Inter-Wave | `1` / `2` / `3` atau tahan `Space` | Walk / Draw / Erase pixel di petak |
| Prep / Inter-Wave | `Enter` | Deploy army dari petak aktif |
| Prep / Battle | `L` | Grab / lepas-lempar army dengan **Lasso Slam** |
| Prep / Battle | `T` | Sambung / putus **Tether** antar 2 army |
| Prep | `E` | Edit (recall) atau Recycle army terdekat |
| Battle | `P` atau **Klik Kanan** | Buka / tutup Rune Grid `5×5` |
| Battle (Rune Grid) | `WASD` atau **Klik Kiri / Drag** | Gambar / hapus pixel Rune (gratis Ink) |
| Battle (Rune Grid) | `Enter` | Cast Rune yang cocok |
| Prep / Inter-Wave | `I` atau klik `x`/`+` | Minimize / buka panel `Next Wave` |

---

## 3. Ide Pengembangan Berikutnya (Roadmap Bertahap)

Semua ide di bawah **hanya boleh masuk kalau tetap simpel dan efeknya langsung terlihat secara visual** di layar:

1. **Ekspansi Variasi Rune (Prioritas #1):**
   * **`U` Magnet / Pull Rune:** Menyedot semua musuh ke satu titik — enak banget buat di-combo langsung sama `X` Ink Blast atau lemparan Lasso Slam.
   * **`—` Ink Slash:** Garis tebasan cepat ber-cooldown pendek buat nyicil musuh atau nge-pop Gold Enemy sebelum kabur.
   * **Shop Unlock / Upgrade Rune:** Antar wave, di Buff Shop player bisa memilih membuka Rune baru atau meng-upgrade Rune yang sudah ada (misal `X Blast` jadi radius lebih besar / `Wall` meledak saat hancur).
2. **Synergy Gaya *Balatro* yang Kasat Mata:**
   * **Tether Conduit:** Kartu shop yang mengubah garis putus-putus **Tether** menjadi kawat merah menyala yang langsung menyayat musuh yang melintas di tengahnya (visualnya 100% terbaca, zero hidden math).
   * **Kinetic Shockwave:** Lasso Slam melepaskan gelombang kejut biru yang terlihat jelas di arena.
   * **Ink Interest:** Sisa Ink akhir wave memberi bunga (`+1` per `5` Ink, ditampilkan jelas di badge Ink) + tombol **Reroll** di Shop agar ada keputusan ekonomi *nabung vs belanja*.
3. **Telegraph Serangan Musuh & Interrupt:**
   * Musuh memunculkan tanda **`!`** singkat sebelum memukul keras — kalau player menabrakkan `X` Blast atau Lasso Slam saat tanda `!` muncul, keluar efek `INTERRUPT!` + bonus Ink drop fisik di lantai arena.
4. **Aturan Geometri yang Visual (Hindari Rumus Tersembunyi):**
   * Jika nanti ingin membedakan bentuk army lebih jauh lagi, wajib beri **penanda visual langsung pada sprite & animasinya** (misal: bentuk berlubang `O` punya cincin pusaran yang kelihatan menarik musuh; jangan cuma ubah persentase crit/armor diam-diam).

---

## 4. Cara Menjalankan & Playtest

```powershell
godot --path "c:\Users\Utandra\Documents\Gamevidia\singularity-gamevidia"
```

* Scene utama: `res://scenes/ui/TitleScreen.tscn`
* Stage playable langsung: `res://scenes/levels/Stage1.tscn` s.d. `res://scenes/levels/Stage5.tscn`
