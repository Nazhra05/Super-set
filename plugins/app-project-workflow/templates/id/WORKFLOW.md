# WORKFLOW.md: alur ticket untuk {{PROJECT_NAME}}

Berlaku sejak setup ({{SETUP_DATE}}, W-04). Aturan project di `CLAUDE.md` tetap berlaku penuh; file ini hanya menambahkan cara membagi kerja. Papan kerjanya `TODO.md`, satu file per ticket di `tickets/`.

## Starting a router session
Profil router adalah `.claude/agents/router.md`. Alurnya sama di setiap surface; yang berbeda hanya cara memulai router.
- **Terminal (macOS, Linux, Windows):** dari root project, `claude --agent router --model {{ROUTER_MODEL}} --effort medium` untuk antrian rutin Tier 1 (pakai `--effort high` untuk planning, Tier 2 keamanan/migrasi, atau debugging rumit). Sesi `claude` biasa tetap bekerja seperti sebelumnya.
- **Desktop app** (atau surface lain yang tidak bisa memberi `--agent`): nyalakan router mode dengan menaruh key berikut di `.claude/settings.local.json` (pribadi, tidak di-commit), lalu buka sesi baru di folder project:
  ```json
  {
    "agent": "router",
    "model": "{{ROUTER_MODEL}}",
    "effortLevel": "medium",
    "env": { "WORKFLOW_SURFACE": "desktop" }
  }
  ```
  Ubah `effortLevel` ke `"high"` untuk planning, Tier 2 keamanan/migrasi, atau debugging rumit. Selama key itu ada, setiap sesi baru di project ini pada mesin ini dimulai sebagai router. Hapus keempat key untuk kembali ke sesi biasa. Minta Claude di sesi biasa untuk menyalakan atau mematikannya; cukup mengubah satu file.

## Peran
| Peran | Model / effort | Tugas | Batas |
|---|---|---|---|
| router (sesi utama) | {{ROUTER_MODEL}} / medium (high untuk planning/Tier 2) | merencanakan, menulis brief, dispatch, verify, merge, menulis `TODO.md` | satu-satunya penulis `TODO.md`, `HANDOFF.md`, `DECISIONS.md`, `tickets/`; di `PRD.md` hanya Status dan Bukti sebuah persyaratan; tidak membaca file kode mentah |
| scoper | {{EXPLORE_MODEL}} / low | mencari `path:line` dan mengembalikan draf ticket siap pakai | read-only, laporan maksimal 35 baris |
| worker | {{WORKER_MODEL}} / low | mengerjakan satu ticket di workspace yang ditugaskan (checkout utama untuk direct execution, atau worktree untuk isolated execution) | hanya file di Allow, tanpa commit |
| tester | {{TESTER_MODEL}} / medium | test red-green, mutation check di workspace yang ditugaskan | hanya file test |
| reviewer | opus atau sonnet / high, sesuai tingkat risiko (di bawah) | review read-only atas ticket dan diff di workspace yang ditugaskan | tidak menulis, tidak menjalankan test |
| Explore | {{EXPLORE_MODEL}} / low | mencari lokasi (`path:line`) | bukan untuk menilai logika atau keamanan |

## Siklus ticket
`Ready` → `In progress` (snapshot direct diambil atau worktree dibuat) → `Review` (worker/tester selesai) → `Verified` (guard, verify, reviewer bersih) → `Merged` (atau di-commit di working branch pada direct execution) → `Done`. Ketika `tester` berjalan sebelum `worker` untuk menulis test merah (red), router menjalankan `guard.sh` dan memastikan test baru memang gagal sebelum men-dispatch `worker` agar verify lulus hijau. Dua kali gagal: router mengambil alih, memecah ticket, atau mendiagnosis lalu menulis brief perbaikan baru (menaikkan model kalau perlu); tidak ada percobaan ketiga yang sama tanpa diagnosis, dan router tidak berhenti untuk menunggu pemilik (W-06).

### Antrian, merge, dan push (W-06)
- Router menjalankan "Execution order" di `TODO.md` sampai kosong, tanpa `Ready` per ticket. Item Inbox atau `Proposed` boleh dinaikkan menjadi ticket berikutnya kalau tidak butuh keputusan pemilik dan bisa dibatalkan; alasannya ditulis satu baris di antrian.
- Merge `--no-ff` ke working branch (atau commit file `Allow` saja pada direct execution) tanpa persetujuan setelah guard, verify, dan reviewer bersih. Merge dianggap berhasil kalau suite setelah merge hijau, worktree sudah dihapus, dan data test sudah dibersihkan; baru setelah itu ticket lain di repo yang sama boleh di-merge atau dimulai.
- Push otomatis setelah satu ticket kalau repo punya remote. Ticket kecil boleh berbagi push dengan ticket berikutnya; tidak boleh ada commit working branch yang belum di-push di akhir sesi. Dokumen di-commit di akhir setiap ticket.
- Laporan ke pemilik: satu ringkasan singkat (maksimal 8 sampai 10 baris) per pasang ticket dan satu ketika antrian kosong, selalu menulis `<ID> (<judul singkat>)` (bukan ID saja), dengan 3 butir: (1) **Done**, (2) **Next** (ditambah pengingat `/compact` hanya saat konteks 50% atau lebih, atau `/clear` saat pindah ke task yang tidak terkait), dan (3) **Needs your decision**. Ketika satu alur pengguna (end-to-end user journey) web UI selesai secara utuh (bukan per satu halaman terisolasi) dan skill `first-time-user-review` terpasang, tawarkan satu kali di **Needs your decision** (tidak pernah dijalankan otomatis).

### Tingkat risiko reviewer (W-05)
| Jenis ticket | Reviewer |
|---|---|
| Auth, session, otorisasi, keamanan | opus |
| E2E, test, logika biasa | sonnet |
| Hanya teks atau dokumen | tidak ada |

Satu putaran perbaikan atas temuan reviewer boleh diverifikasi router tanpa review kedua, asalkan setiap temuan punya bukti (output perintah atau baris kode). Pengecualian: ticket auth, session, otorisasi, dan keamanan selalu di-review ulang.

### Tier eksekusi berdasarkan risiko (W-10)
Tier risiko menentukan **ketatnya verifikasi dan review**; isolasi eksekusi (`direct` vs `isolated`) dipilih terpisah sesuai strategi adaptif di bawah.
| Tier | Cakupan | Alur verifikasi dan review |
|---|---|---|
| Tier 0 (Trivial) | Teks, dokumen, config kecil, copy satu file tanpa logika | `Executor: router` langsung, tanpa scoper/reviewer; jalankan verify/suite relevan |
| Tier 1 (Standard) | Fitur rutin, iterasi UI/visual, bug biasa, refactor terbatas | `scoper` (bila path belum pasti) + `worker` (workspace direct atau worktree) + `guard.sh` + `verify.sh` + reviewer `sonnet` + commit atau `wt.sh land` |
| Tier 2 (Risiko tinggi) | Auth, session, otorisasi, keamanan, migrasi database, logika bisnis kritis | `scoper` + `tester` (red + `guard.sh`) + `worker` (green) + `tester` (mutation check untuk keamanan) + `guard.sh` + `verify.sh` + reviewer `opus` (selalu di-review ulang setelah perbaikan) + commit atau `wt.sh land` |

### Strategi eksekusi adaptif: Direct vs Isolated (W-10)
Isolasi eksekusi harus didasari kebutuhan dan risiko task, bukan dipaksakan untuk setiap perubahan. Pilih strategi paling sederhana yang aman memenuhi syarat ticket, dan catat alasan 1 baris di `tickets/<ID>.md` (`Execution: direct | isolated (...)`).
- **Direct Execution (checkout utama, tanpa worktree/branch tambahan):** dipilih untuk kerja sekuensial atau iteratif (iterasi UI/visual, prototype, perbaikan lokal, atau stack build berat seperti Rust agar tidak recompile dari nol) saat working tree tidak memiliki kode dirty yang tumpang tindih. Tetap menjaga verifikasi Tier penuh (`guard.sh --baseline`, `verify.sh`, `reviewer`).
- **Isolated Execution (`git worktree` lewat `tools/wt.sh`):** dipilih untuk ticket paralel yang independen, working tree yang memiliki kode dirty berisiko false green atau tumpang tindih dengan `Allow`, refactor berisiko, atau task yang butuh dependency terpisah (`--fresh-deps`).
- **Pengaman wajib Direct Execution:**
  1. Periksa `git status` dan branch aktif dulu; jangan jalankan perintah git destruktif (`reset --hard`, `clean -fd`) tanpa persetujuan pemilik.
  2. Maksimal **satu penulis aktif** di checkout utama pada satu waktu; jangan campurkan beberapa penulis paralel di working tree utama.
  3. Selalu jalankan `tools/guard.sh --snapshot . _wt/.baseline-<ID>` sebelum dispatch (bahkan saat working tree bersih) untuk mengunci SHA `HEAD` awal dan mencatat hash file dirty pre-existing. Jika file source dirty tumpang tindih dengan `Allow` atau berisiko mencemari `verify.sh`, alihkan ke `isolated`.
  4. Verifikasi lewat `tools/guard.sh --baseline _wt/.baseline-<ID> . <base> tickets/<ID>.md` (gagal pada `COMMITTED`, `BASELINE-ALLOW-OVERLAP`, `BASELINE-MODIFIED`, `OUT-OF-SCOPE`, atau pelemahan test) dan `tools/verify.sh . tickets/<ID>.md`, lalu stage HANYA file `Allow` ticket (`git add -- <files>`, jangan `git add -A`) sebelum commit dan menghapus `_wt/.baseline-<ID>`.

### Migrasi database dan perubahan schema
- Pisahkan database test secara ketat dari database dev lokal atau produksi.
- Setiap ticket migrasi/schema (Tier 2) wajib membuktikan migration up dan rollback/down (jika didukung stack) di blok `Verify`, serta memperbarui file canonical schema / sumber kebenaran (plus `ARCHITECTURE.md` bila entitas inti berubah) di ticket yang sama.
- Perubahan schema destruktif pada data existing atau produksi (drop tabel/kolom, alter yang memotong data) selalu menunggu di "Still needs owner approval".

### Bukti test
- Router menimbang kedalaman test per ticket (W-06): teks, dokumen, atau config tanpa logika tidak perlu test baru, cukup suite yang relevan; test baru hanya di tempat perilakunya bisa salah. Alasannya ditulis satu baris di ticket.
- Logika auth/keamanan: red-green dan mutation check (aturan 5 di `CLAUDE.md`).
- E2E: setiap assertion baru dibuktikan merah dengan merusak alurnya sebentar; test harus gagal. Hijau saja bukan bukti (assertion kosong tetap lulus).

## Tools (`tools/`)
- `workflow.conf`: repo (`alias|path|working branch[|install_cmd]`), `COPY_FILES`, `INSTALL_CMD` default, `WORKTREE_LINK_DIRS` opsional (pasangan link read-only `dir|lockfile`), `RESIDUAL_CACHE_DIRS`, `LAND_MODE` (`merge` atau `pr`), pola guard, dan `VERIFY_TIMEOUT`.
- `wt.sh add|rm|check|land|status <repo-alias> [ID] [argumen...]`:
  - `add [--fresh-deps]`: membuat worktree di `_wt/<ID>-<alias>`, branch `t/<ID>` dari working branch, menyalin `COPY_FILES` tanpa membacanya, menautkan entri `WORKTREE_LINK_DIRS` lewat NTFS junction (Windows) atau symlink (POSIX) bila `--fresh-deps` tidak dipakai dan lockfile cocok, atau menjalankan `INSTALL_CMD` khusus repo/default. Selalu pakai `--fresh-deps` saat ticket mengubah dependency atau lockfile.
  - `check`: menjalankan `guard.sh`, `verify.sh`, dan `git diff --stat` dalam satu perintah sebelum commit apa pun.
  - `land "<pesan-commit>"`: pada mode `merge` (default), memastikan checkout utama berada di working branch dengan nol tumpang tindih file terhadap perubahan belum di-commit (menjaga file dirty lain yang tidak terkait), menjalankan `guard.sh`, commit di `t/<ID>`, merge `--no-ff`, memperbarui dependency di checkout utama bila lockfile terkonfigurasi berubah, menjalankan ulang `verify.sh` di working branch **sebelum** menghapus worktree (membatalkan merge dan mempertahankan worktree jika verify pasca-merge gagal); pada mode `pr`, menjalankan `guard.sh` dan `verify.sh`, commit, push `t/<ID>`, membuat PR lewat `gh` bila tersedia, lalu menghapus worktree.
  - `rm`: menolak worktree dengan perubahan yang belum di-commit (`WT_DISCARD=1` untuk sengaja membuangnya), melepas junction/symlink `WORKTREE_LINK_DIRS` secara aman terlebih dulu agar folder utama tidak tersentuh, menghapus worktree beserta sisa shell reparse-point `RESIDUAL_CACHE_DIRS`, dan menjalankan `branch -d` (menolak kalau belum di-merge).
  - `status`: inventaris read-only worktree terdaftar (`dirty`, `ahead`, jumlah link) dan folder sisa yang tidak terdaftar di `_wt/`.
- `guard.sh [--baseline <file>] <workspace> <base> <ticket>` dan `guard.sh --snapshot <workspace> <out-file>`: gagal kalau ada file di luar Allow (`*` hanya satu direktori; `**` lintas direktori), daftar Allow kosong, test yang dihapus, penanda skip/only/todo yang ditambahkan (baik di file test lama maupun file test baru yang untracked), baris assertion yang berkurang di file test, atau commit apa pun di atas base (subagent tidak boleh commit). Pada Direct Execution, `--snapshot` mengunci SHA `HEAD` awal beserta hash file dirty, dan `--baseline` gagal pada `COMMITTED` (bahkan di working branch), `BASELINE-ALLOW-OVERLAP`, atau `BASELINE-MODIFIED` sambil mengabaikan file dirty lain yang tidak tersentuh.
- `verify.sh <wt> <ticket>`: menjalankan setiap baris non-komentar di blok `verify` ticket, hanya mencetak 3 baris non-kosong terakhir dan exit code saat lulus (atur `VERIFY_VERBOSE=1` untuk output lengkap) atau 30 baris terakhir saat gagal, serta gagal jika blok tidak ada atau kosong (mendukung `VERIFY_TIMEOUT` opsional dari `workflow.conf`).
- `vault.sh sync|status|link <dir>|init <dir> [--link]|inbox <domain> <issue> [context] [idea]`: helper opsional untuk Agent Vault eksternal (W-11). Membaca `AGENT_VAULT_PATH` atau `tools/workflow.local.conf` yang di-gitignore (`VAULT_PATH`); `sync` menyalin file `*.md` secara read-only ke `.vault-cache/` (di-gitignore) dan exit `0` dengan senyap bila belum dikonfigurasi; `init <dir> [--link]` membuat 3 file kerangka kosong (`index.md`, `_TEMPLATE.md`, `_INBOX.md`) di luar repo tanpa menimpa file yang sudah ada; `inbox` menambahkan 1 baris catatan terformat ke `<vault>/_INBOX.md` (tidak pernah menyentuh aturan aktif; dijalankan hanya setelah persetujuan eksplisit pemilik).
- `statusline.js`: status line yang menyimpan JSON status Claude Code ke `.claude/usage.json` untuk pengecekan pemakaian di bawah. Hanya berjalan di terminal.

## Batas paralel dan sumber daya bersama
- Maksimal 2 subagent sekaligus, hanya untuk ticket yang benar-benar independen. Ticket kecil (teks, satu baris) dikerjakan router langsung (`Executor: router`).
- Sumber daya bersama (masing-masing hanya boleh dipakai satu ticket pada satu waktu): {{SHARED_RESOURCES}}
- Verifikasi akhir (seluruh suite sebelum merge) hanya berjalan ketika tidak ada ticket lain yang berjalan.
- Kegagalan yang hilang saat dijalankan ulang masuk Inbox di `TODO.md`; tidak diabaikan.

## Pengecekan sebelum mulai
Tambahkan satu baris di sini untuk setiap prasyarat yang dibuktikan oleh run yang gagal; hapus setelah penyebabnya diperbaiki.
- Jangan `cd` ke worktree di shell utama; pakai subshell `( cd ... && ... )` atau `git -C`. Shell yang masih berada di folder itu membuat `wt.sh rm` gagal (folder terkunci di Windows).
- Commit ticket dan `wt.sh rm` dijalankan sebagai perintah terpisah; cek `git log` di worktree dulu.

## Context and tokens
- Router membaca `TODO.md`, ticket aktif, dan laporan subagent (maksimal 40 baris). Router tidak membaca transkrip atau diff lengkap.
- Status terkini ada di file ticket, jadi `/compact` di batas ticket (atau `/clear` saat pindah ke task yang sama sekali tidak terkait) tidak menghilangkan apa pun. Jaga dokumen yang selalu dibaca tetap ramping: batasi `## Done log` di `TODO.md` maksimal 10 sampai 15 entri terbaru (arsipkan entri lama ke `docs/DONE_ARCHIVE.md` atau andalkan `git log`), jaga `HANDOFF.md` di bawah 40 baris (status terkini saja), dan gabungkan (batch) perbaikan kecil Tier 1 yang saling terkait ke satu ticket agar tidak membayar biaya spawn terpisah.
- Subagent tidak melihat percakapan; semua konteks ada di ticket. Jaga brief router tetap ramping: tulis tujuan bersih dari pemilik, target `path:line` yang sempit, dan path file referensi visual/dokumen secara langsung (jika ada) agar `worker` dan `reviewer` memeriksanya sendiri, bukan mengandalkan prosa router.
- **Agent Vault opsional (W-11):** di awal sesi router menjalankan `tools/vault.sh sync` sekali (langsung exit 0 bila belum dikonfigurasi). Bila `.vault-cache/index.md` ada, `scoper` melakukan lookup dua tingkat (`index.md` -> `<domain>/index.md` yang cocok lewat `Trigger`) dan mencantumkan path file eksak `<repo-root>/.vault-cache/<domain>/<rule>.md` (maksimal 2 sampai 3) di `## Context` ticket tanpa meringkasnya. `worker` dan `reviewer` membaca file aturan penuh tersebut langsung dan boleh melakukan self-trigger di tengah pengerjaan dengan memeriksa `<repo-root>/.vault-cache/<domain>/index.md` (hanya membuka file aturan yang cocok, bukan seluruh vault). Dokumen project selalu menang atas aturan vault; aturan aktif di vault tetap 100% read-only dari project, dan router menambahkan 1 baris kandidat lewat `tools/vault.sh inbox` hanya setelah persetujuan eksplisit pemilik.
- Budget per ticket ada di ticket (`maxTurns`, retry maksimal 2). Ukuran ticket mengikuti W-07: muat dalam sekitar 60% batas giliran agent (tester maksimal 6 sampai 8 mutasi, worker sekitar 8 file, reviewer 5 butir cek eksplisit); brief menyebut batas tool call untuk laporan.
- **Pemakaian dan konteks (W-06):** di terminal, baca `.claude/usage.json` (ditulis oleh `tools/statusline.js`) sebelum memulai ticket dan sebelum dispatch, misalnya `node -e "const u=require('./.claude/usage.json');console.log(u.savedAt,u.context_window?.used_percentage,u.rate_limits)"`.
  - Pemakaian 5 jam atau 7 hari di atas 90%: hanya kerja yang pasti selesai dengan bersih, tanpa dispatch baru dan tanpa run panjang. Kalau tidak ada: berhenti, siapkan handoff, laporkan waktu reset. File tidak ada atau lebih tua dari 10 menit = tidak diketahui, perlakukan sebagai di atas 90%.
  - Konteks 50% atau lebih: siapkan compact di batas ticket (ticket, `TODO.md`, `HANDOFF.md` terkini; dokumen sudah di-commit; tidak ada subagent berjalan), lalu minta pemilik menjalankan `/compact` (jangan meminta `/compact` secara otomatis tiap pasang ticket bila konteks masih rendah).
  - **Desktop app tidak menjalankan status line** (dicek 2026-11-11: sesi desktop tidak mengubah `usage.json`), jadi file itu tidak diperbarui di sana (`WORKFLOW_SURFACE=desktop`). Router tidak menganggap file yang basi sebagai "di atas 90%". Sebagai gantinya, router menjaga setiap batas ticket siap compact (file di atas terkini, dokumen sudah di-commit), dan ketika app menampilkan pemberitahuan batas pemakaian, router menyelesaikan bagian yang sedang dipegang saja, memperbarui ticket, `TODO.md`, dan `HANDOFF.md`, meng-commit dokumen, lalu berhenti dengan laporan sisa pekerjaan.
- **Laporan sesi:** di akhir sesi router menulis `{{SESSION_REPORT_DIR}}/Session_<date>_<topic>.md`: ticket yang selesai, keputusan, temuan Inbox, dan rincian biaya (token per agent dari pemberitahuan selesai, biaya USD dari `.claude/usage.json` atau `/cost`), termasuk token dari run yang terpotong dan jumlah spawn per ticket (W-07).

## Still needs owner approval
{{IRREVERSIBLE_ACTIONS}}, `reset --hard`, force-push, penghapusan massal di luar data test sendiri, menghapus atau melemahkan test, instalasi global, biaya, dan setiap item berstatus `Waiting decision`. Merge ke working branch dan push dilakukan router. Subagent tidak pernah commit, push, atau merge.

## Batasan yang diketahui
- `.claude/settings.json` menolak tool Read untuk `.env`, `.env.local`, `.env.production`. Ini tidak mencakup `cat` lewat Bash; itu tetap memunculkan prompt. Commit oleh subagent ditangkap `guard.sh`, bukan oleh deny global, karena deny global juga akan memblokir commit yang diperintahkan pemilik di sesi utama.
- Tool Edit/Write milik router tidak bisa dibatasi per path; disiplinnya ada di prompt.
- `effort` di frontmatter agent tidak terdokumentasi berlaku untuk sesi utama, jadi `--effort medium` (atau `--effort high` untuk planning, Tier 2 keamanan/migrasi, atau debugging rumit) menjadi bagian dari perintah peluncuran.
