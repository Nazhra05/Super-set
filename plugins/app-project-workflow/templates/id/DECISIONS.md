# DECISIONS: log keputusan untuk {{PROJECT_NAME}}

Dua seri. **W-xx** adalah keputusan workflow yang diwarisi dari plugin App Project Workflow; isinya menjelaskan mengapa aturan di `CLAUDE.md`, `WORKFLOW.md`, dan agent berbentuk seperti sekarang. Ubah hanya dengan menulis keputusan project baru yang menggantikannya, beserta alasannya. **D-xx** adalah keputusan project ini sendiri, mulai dari D-01.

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

### W-04 Alur ticket dengan router, worktree, dan subagent
- **Alasan:** bekerja satu item per satu item lambat begitu papan sudah berbentuk ticket, tetapi agent tanpa pengawasan membuat banyak kesalahan.
- **Keputusan:** sesi utama router merencanakan dan memverifikasi; subagent worker, tester, reviewer, dan Explore masing-masing mengerjakan satu ticket di git worktree yang dibuat `tools/wt.sh`. `tools/guard.sh` mengecek lingkup dan integritas test secara deterministik; `tools/verify.sh` menjalankan done criteria ticket. Laporan subagent adalah klaim; router menjalankan ulang guard dan verify. Di luar alur router, subagent dibuat hanya kalau pemilik meminta. Skill superpowers untuk subagent dan worktree tidak dipasang; `WORKFLOW.md`, `tools/`, dan `.claude/agents/` menggantikannya.

### W-05 Reviewer sesuai tingkat risiko
- **Alasan:** dalam pemakaian nyata reviewer memakai 56% sampai 80% token dari agent yang di-review-nya, dan reviewer sonnet cukup tajam untuk ticket test.
- **Keputusan:** opus untuk auth, session, otorisasi, keamanan; sonnet untuk E2E, test, logika biasa; tanpa reviewer untuk perubahan teks saja. Satu putaran perbaikan boleh diverifikasi router dengan bukti, kecuali ticket keamanan, yang selalu di-review ulang. Ini hanya mengukur kesalahan yang tertangkap; kesalahan yang lolos dari semua lapisan tidak terukur.

### W-06 Router berjalan sendiri; persetujuan hanya untuk yang tidak bisa dibatalkan
- **Alasan:** meminta pemilik menyetujui merge, push, dan commit dokumen menambah gesekan tanpa menambah keamanan, karena semuanya bisa dibatalkan.
- **Keputusan:** router mengerjakan execution order tanpa `Ready` per ticket, mendaratkan setiap ticket terverifikasi lewat `tools/wt.sh land` (pada `LAND_MODE=merge`, merge `--no-ff` ke working branch dan menjalankan ulang `verify.sh` sebelum menghapus worktree lalu push; pada `LAND_MODE=pr`, push branch `t/<ID>` dan membuka Pull Request untuk repo tim atau protected branch), dan menaikkan item Inbox yang tidak butuh keputusan pemilik. Setelah dua kegagalan, router mendiagnosis atau mengambil alih, bukan menunggu. Kedalaman test ditimbang per ticket. Tetap butuh persetujuan: daftar di `WORKFLOW.md`. Penjaga pemakaian: di atas 90% batas 5 jam atau 7 hari (atau tidak diketahui), hanya kerja yang pasti selesai dengan bersih; pada konteks 60%, siapkan compact di batas ticket. Laporan sekali per pasang ticket, ditambah laporan sesi dengan rincian biaya.

### W-07 Ticket diukur agar muat dalam batas giliran agent
- **Alasan:** agent berhenti di `maxTurns` tanpa laporan; pada satu hari yang diukur, 36% token subagent terbuang di run yang terpotong. Menaikkan batas hanya memperbesar run yang gagal.
- **Keputusan:** budget di ticket sama dengan `maxTurns` agent; pekerjaan diukur sekitar 60% darinya (tester maksimal 6 sampai 8 mutasi, worker sekitar 8 file, reviewer 5 butir cek eksplisit). Setiap brief menyebut tool call tempat laporan harus dikirim (batas dikurangi 8). Setiap spawn memakan sekitar 20k sampai 25k token untuk membaca ulang, jadi kerja Tier 0 dikerjakan router langsung dan perbaikan kecil Tier 1 yang saling terkait digabungkan (batch) ke satu ticket (tetap menjaga isolasi worktree dan `guard.sh` untuk logika aplikasi). Biarkan `tools/verify.sh` ringkas saat lulus (3 baris non-kosong terakhir; 30 baris saat gagal atau `VERIFY_VERBOSE=1`), batasi `## Done log` di `TODO.md` maksimal 10 sampai 15 entri, dan jaga `HANDOFF.md` di bawah 40 baris. Laporan sesi mencatat token per agent, run yang terpotong, dan spawn per ticket supaya ukurannya bisa disetel dengan data.

### W-08 Lima skill disiplin, cakupan project, tanpa hook
- **Keputusan:** project membawa lima skill di `.claude/skills/`: `verification-before-completion` (bukti sebelum klaim), `systematic-debugging` (akar masalah, bukan tebakan), `test-driven-development` (hanya logika bisnis), `receiving-code-review` (tidak asal setuju), `writing-plans` (langkah kecil, dijalankan lewat alur ticket atau langsung). Sengaja tidak dipasang: skill atau hook SessionStart yang memaksa ritual sebelum setiap balasan (menghabiskan konteks dan bertabrakan dengan "diskusi vs eksekusi"), skill permintaan review yang menduplikasi `/code-review` dan `/security-review` bawaan, dan skill subagent atau worktree terpisah (alur ticket di W-04 sudah mencakupnya). Lisensi dan perubahan: `.claude/skills/NOTICE`.

### W-09 Satu tempat untuk status; file instruksi pendek
- **Keputusan:** status kerja hanya ada di `TODO.md` dan `HANDOFF.md`; dokumen lain tidak memuat angka status. `CLAUDE.md` dan `AGENTS.md` tetap pendek dan merujuk dokumen alih-alih menyalinnya. Tidak ada aturan yang mewajibkan agent membaca semua dokumen atau melaporkan skill di setiap balasan; ritual seperti itu diabaikan atau menghabiskan konteks dalam pemakaian nyata.

### W-10 Tier eksekusi berdasarkan risiko (Tier 0, 1, 2)
- **Alasan:** menjalankan alur penuh worktree, scoper, tester, worker, dan reviewer untuk perubahan sepele memboroskan token dan memperlambat kerja rutin, sedangkan melewatkan red-green, mutation check, atau review ketat pada auth, keamanan, dan migrasi database memicu regresi mahal.
- **Keputusan:** setiap ticket mencantumkan tier risiko di `tickets/<ID>.md`: Tier 0 (dokumen, config, atau copy satu file tanpa logika: dikerjakan langsung oleh `router` dengan verify, tanpa worktree atau subagent), Tier 1 (fitur standar, bug biasa, refactor terbatas: worktree + `worker` + `wt.sh check` + reviewer tier ringan + `wt.sh land`), dan Tier 2 (auth, session, otorisasi, keamanan, migrasi database, atau logika bisnis kritis: worktree + `tester` fase red + `worker` fase green + mutation check untuk keamanan + reviewer terkuat yang selalu di-review ulang setelah perbaikan + `wt.sh land`).

### W-11 Agent Vault eksternal opsional dengan retrieval dua tingkat
- **Alasan:** pelajaran engineering dan desain pribadi sering berulang lintas project, tetapi menyalin kumpulan aturan besar ke setiap repo mengotori riwayat git tim dan membengkakkan konteks subagent.
- **Keputusan:** Agent Vault eksternal opsional dapat dihubungkan secara lokal lewat `AGENT_VAULT_PATH` atau `tools/workflow.local.conf` yang di-gitignore (tidak pernah di-commit), atau diinisialisasi secara bersih di luar repo lewat `tools/vault.sh init <dir> --link` (hanya tiga file kerangka kosong: `index.md`, `_TEMPLATE.md`, `_INBOX.md`, yang tumbuh lewat Failure-Driven Vaulting). Saat dikonfigurasi, router menjalankan `tools/vault.sh sync` sekali di awal sesi untuk menyalin file `*.md` secara read-only ke `.vault-cache/` (di-gitignore), lalu `scoper` melakukan lookup dua tingkat (`index.md` -> `<domain>/index.md` yang cocok -> maksimal 2 sampai 3 aturan relevan) dan menyaringnya ke `## Context` di `tickets/<ID>.md` sehingga agent di worktree tidak pernah menelusuri vault. Dokumen project selalu menang atas aturan vault. Aturan aktif di vault tetap 100% read-only dari project; untuk kesalahan berulang lintas project, agent mengusulkan 1 baris kandidat dan router menambahkannya ke `<vault>/_INBOX.md` lewat `tools/vault.sh inbox` hanya setelah persetujuan eksplisit pemilik. Saat belum dikonfigurasi, `tools/vault.sh sync` langsung exit 0 dengan senyap tanpa overhead.

## B. Keputusan project
{{PROJECT_DECISIONS}}

## C. Menunggu pemilik
{{WAITING_DECISIONS}}
