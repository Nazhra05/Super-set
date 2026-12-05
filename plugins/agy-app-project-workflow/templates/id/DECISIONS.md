# DECISIONS: log keputusan untuk {{PROJECT_NAME}}

Dua seri. **W-xx** adalah keputusan workflow yang diwarisi dari plugin App Project Workflow; isinya menjelaskan mengapa aturan di `AGENTS.md`, `WORKFLOW.md`, dan subagent berbentuk seperti sekarang. Ubah hanya dengan menulis keputusan project baru yang menggantikannya, beserta alasannya. **D-xx** adalah keputusan project ini sendiri, mulai dari D-01.

Format per entri: judul dengan status dan tanggal, lalu Alasan, Keputusan, Konsekuensi (file yang berubah).

## A. Keputusan workflow (diwarisi saat setup, {{SETUP_DATE}})
Setiap aturan ditambahkan setelah kegagalan nyata dalam pemakaian. Buktinya ditulis singkat supaya alasannya tidak diperdebatkan ulang.

### W-01 Verifikasi lewat tool; test tidak dianggap asli
- **Alasan:** agent melaporkan "selesai" dan "lulus" untuk pekerjaan yang ternyata belum. Dalam pemakaian nyata, mematikan verifikasi tanda tangan sepenuhnya tetap membuat seluruh suite hijau, dan seorang tester dua kali melaporkan escape string yang tidak ada di file.
- **Keputusan:** klaim butuh output perintah yang baru dijalankan. Laporan agent dan dokumen lama bukan bukti. Angka status dikutip dari output perintah beserta tanggal, atau tidak ditulis. Setiap test baru dibuktikan merah sebelum perbaikan; logika otorisasi dan keamanan juga mendapat mutation check (rusak pengecekannya, test harus gagal, kembalikan, bandingkan dengan backup). Test yang sudah ada diaudit bertahap saat menjadi relevan.

### W-02 YAGNI untuk kode baru dan lama
- **Alasan:** agent sebelumnya menambahkan banyak baris yang tidak dipakai siapa pun. Mengaudit test saja tidak menyentuh kode berlebih yang masih berjalan.
- **Keputusan:** setiap baris harus punya pemakai nyata hari ini: persyaratan di `PRD.md` atau pemanggil di kode. Tiga pertanyaan per kandidat: (1) siapa yang memanggil atau memakainya (dibuktikan dengan grep atau test)? (2) ID persyaratan mana di `PRD.md` yang dilayaninya? (3) apa yang rusak kalau dihapus (dibuktikan dengan suite hijau)? Tanpa jawaban untuk (1) dan (2), kode itu menjadi kandidat penghapusan. Tidak ada refactor besar atas nama YAGNI. Daftar "fungsi tanpa referensi" dari tool hanya titik awal (banyak positif palsu dari template dan entry point framework).

### W-03 Kode lama: kunci perilaku dulu; TDD untuk logika baru
- **Keputusan:** sebelum mengubah kode lama yang kualitasnya tidak diketahui: pahami perilaku pentingnya, kunci dengan test yang terbukti jujur lewat mutation (W-01), ubah dalam langkah kecil, review diff dengan YAGNI (W-02), jalankan seluruh suite. Logika baru dengan aturan jelas: TDD murni (test gagal dulu). Test tidak menggantikan code review: test menjawab "apakah perilakunya benar", review menjawab "apakah kode ini layak dipertahankan".

### W-04 Alur ticket dengan router, eksekusi workspace adaptif, dan subagent
- **Alasan:** bekerja satu item per satu item lambat begitu papan sudah berbentuk ticket, tetapi agent tanpa pengawasan membuat banyak kesalahan.
- **Keputusan:** sesi utama router (`.agents/skills/router/`) merencanakan dan memverifikasi; subagent worker, tester, reviewer, dan Explore (`.agents/agents/`) masing-masing mengerjakan satu ticket di workspace yang ditugaskan (Direct Execution di checkout utama untuk kerja sekuensial/bersih, atau Isolated Execution di git worktree lewat `tools/wt.sh` untuk kerja paralel, berisiko, atau butuh dependency terpisah). `tools/guard.sh` mengecek lingkup, integritas test, serta SHA `HEAD` awal/hash baseline secara deterministik; `tools/verify.sh` menjalankan done criteria ticket. Laporan subagent adalah klaim; router menjalankan ulang guard dan verify. Di luar alur router, subagent dibuat hanya kalau pemilik meminta.

### W-05 Reviewer sesuai tingkat risiko
- **Alasan:** dalam pemakaian nyata reviewer memakai 56% sampai 80% token dari agent yang di-review-nya, dan model reviewer yang lebih ringan cukup tajam untuk ticket test.
- **Keputusan:** `inherit` (Gemini 4 Neon, atau `pro` bila sesi utama bukan Neon) untuk auth, session, otorisasi, keamanan; `flash` (Gemini 4 Hydrogen) untuk E2E, test, logika biasa; tanpa reviewer untuk perubahan teks saja. Satu putaran perbaikan boleh diverifikasi router dengan bukti, kecuali ticket keamanan, yang selalu di-review ulang. Ini hanya mengukur kesalahan yang tertangkap; kesalahan yang lolos dari semua lapisan tidak terukur.

### W-06 Router berjalan sendiri; persetujuan hanya untuk yang tidak bisa dibatalkan
- **Alasan:** meminta pemilik menyetujui merge, push, dan commit dokumen menambah gesekan tanpa menambah keamanan, karena semuanya bisa dibatalkan.
- **Keputusan:** router mengerjakan execution order tanpa `Ready` per ticket, mendaratkan setiap ticket terverifikasi (lewat commit selektif file `Allow` pada direct execution, atau `tools/wt.sh land` pada isolated execution: `LAND_MODE=merge` memastikan nol tumpang tindih file, merge `--no-ff`, dan menjalankan ulang `verify.sh` sebelum menghapus worktree lalu push; `LAND_MODE=pr` push `t/<ID>` dan membuka Pull Request), dan menaikkan item Inbox yang tidak butuh keputusan pemilik. Setelah dua kegagalan, router mendiagnosis atau mengambil alih, bukan menunggu. Kedalaman test ditimbang per ticket. Tetap butuh persetujuan: daftar di `WORKFLOW.md`. Batas ticket dijaga siap compact; minta `/compact` saat konteks 50% atau lebih (bukan otomatis setiap pasang ticket). Laporan sekali per pasang ticket, ditambah laporan sesi.

### W-07 Ticket diukur agar muat dalam batas giliran agent
- **Alasan:** agent berhenti di `maxTurns` tanpa laporan; pada satu hari yang diukur, 36% token subagent terbuang di run yang terpotong. Menaikkan batas hanya memperbesar run yang gagal.
- **Keputusan:** budget di ticket sama dengan `maxTurns` agent; pekerjaan diukur sekitar 60% darinya (tester maksimal 6 sampai 8 mutasi, worker sekitar 8 file, reviewer 5 butir cek eksplisit). Setiap brief menyebut tool call tempat laporan harus dikirim (batas dikurangi 8). Setiap spawn memakan sekitar 20k sampai 25k token untuk membaca ulang, jadi kerja Tier 0 dikerjakan router langsung dan perbaikan kecil Tier 1 yang saling terkait digabungkan (batch) ke satu ticket (tetap menjaga isolasi worktree dan `guard.sh` untuk logika aplikasi). Biarkan `tools/verify.sh` ringkas saat lulus (3 baris non-kosong terakhir; 30 baris saat gagal atau `VERIFY_VERBOSE=1`), batasi `## Done log` di `TODO.md` maksimal 10 sampai 15 entri, dan jaga `HANDOFF.md` di bawah 40 baris.

### W-08 Lima skill disiplin ditambah penjaga hook `.env`
- **Keputusan:** project membawa lima skill disiplin di `.agents/skills/` (`verification-before-completion`, `systematic-debugging`, `test-driven-development`, `receiving-code-review`, `writing-plans`) ditambah skill `router` dan penjaga `.env` `PreToolUse` di `.agents/hooks.json`. Project web UI juga bisa memilih memasang skill opsional `first-time-user-review` (review browser black-box multi-persona lewat `agent-browser`, diam sampai ditawarkan router pada milestone user journey UI yang selesai dan disetujui pemilik). Sengaja tidak dipasang: skill atau hook `SessionStart` yang memaksa ritual sebelum setiap balasan (menghabiskan konteks dan bertabrakan dengan "diskusi vs eksekusi"). Lisensi dan perubahan: `.agents/skills/NOTICE`.

### W-09 Satu tempat untuk status; file instruksi pendek
- **Keputusan:** status kerja hanya ada di `TODO.md` dan `HANDOFF.md`; dokumen lain tidak memuat angka status. `AGENTS.md` tetap pendek dan merujuk dokumen alih-alih menyalinnya. Tidak ada aturan yang mewajibkan agent membaca semua dokumen atau melaporkan skill di setiap balasan; ritual seperti itu diabaikan atau menghabiskan konteks dalam pemakaian nyata.

### W-10 Tier eksekusi berdasarkan risiko (Tier 0, 1, 2) dan isolasi adaptif
- **Alasan:** menjalankan alur penuh worktree, scoper, tester, worker, dan reviewer untuk setiap perubahan sepele atau sekuensial memboroskan disk, waktu build, dan token, sedangkan melewatkan red-green, mutation check, atau review ketat pada auth, keamanan, dan migrasi database memicu regresi mahal.
- **Keputusan:** pisahkan **tier risiko** (ketatnya verifikasi dan review) dari **isolasi eksekusi** (`direct` vs `isolated`). Setiap ticket mencantumkan tier risiko di `tickets/<ID>.md`: Tier 0 (dokumen, config, atau copy satu file tanpa logika: dikerjakan langsung oleh `router` dengan verify, tanpa subagent), Tier 1 (fitur standar, iterasi UI, bug biasa, refactor terbatas: `worker` + `guard.sh` + `verify.sh` + reviewer tier ringan), dan Tier 2 (auth, session, otorisasi, keamanan, migrasi database, atau logika bisnis kritis: `tester` fase red + `worker` fase green + mutation check untuk keamanan + reviewer terkuat yang selalu di-review ulang setelah perbaikan). Isolasi eksekusi dipilih secara kontekstual: `direct` (di checkout utama dengan `guard.sh --snapshot` yang mengunci SHA `HEAD` dan hash file dirty) dipilih untuk kerja sekuensial/iteratif bila tidak ada kode dirty yang tumpang tindih; `isolated` (worktree `tools/wt.sh` dengan reuse read-only `WORKTREE_LINK_DIRS` opsional) dipilih untuk paralelisme nyata, risiko konflik/dirty tree, refactor berisiko, atau dependency terpisah (`--fresh-deps`).

### W-11 Agent Vault eksternal opsional dengan retrieval file penuh dua tingkat dan brief ramping
- **Alasan:** pelajaran engineering dan desain pribadi sering berulang lintas project, tetapi menyalin aturan besar ke setiap repo mengotori riwayat git tim dan membengkakkan konteks; sementara meringkas aturan vault 20 sampai 50 baris di `scoper` atau menerjemahkan referensi visual ke prosa panjang router menghilangkan pola konkret dan memicu halusinasi.
- **Keputusan:** Agent Vault eksternal opsional dapat dihubungkan secara lokal lewat `AGENT_VAULT_PATH` atau `tools/workflow.local.conf` yang di-gitignore (tidak pernah di-commit), atau diinisialisasi di luar repo lewat `tools/vault.sh init <dir> --link` (hanya tiga file kerangka kosong: `index.md`, `_TEMPLATE.md`, `_INBOX.md`, yang tumbuh lewat Failure-Driven Vaulting). Saat dikonfigurasi, router menjalankan `tools/vault.sh sync` sekali di awal sesi untuk menyalin file `*.md` secara read-only ke `.vault-cache/` (di-gitignore). `scoper` melakukan lookup dua tingkat (`index.md` -> `<domain>/index.md` yang cocok lewat `Trigger`) dan mencantumkan maksimal 2 sampai 3 path file eksak `<repo-root>/.vault-cache/<domain>/<rule>.md` (serta path referensi visual bila relevan) di `## Context` `tickets/<ID>.md` tanpa meringkasnya. `worker` dan `reviewer` membaca file aturan penuh tersebut langsung dan boleh melakukan self-trigger di tengah pengerjaan lewat `<repo-root>/.vault-cache/<domain>/index.md` (hanya membuka file aturan yang cocok, bukan seluruh vault). Dokumen project selalu menang atas aturan vault. Aturan aktif di vault tetap 100% read-only dari project; untuk kesalahan berulang lintas project, agent mengusulkan 1 baris kandidat dan router menambahkannya ke `<vault>/_INBOX.md` lewat `tools/vault.sh inbox` hanya setelah persetujuan eksplisit pemilik. Saat belum dikonfigurasi, `tools/vault.sh sync` langsung exit 0 dengan senyap tanpa overhead.

## B. Keputusan project
{{PROJECT_DECISIONS}}

## C. Menunggu pemilik
{{WAITING_DECISIONS}}

