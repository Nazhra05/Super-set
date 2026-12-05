# <ID>: <judul singkat>

- **Repo:** <alias repo dari tools/workflow.conf>
- **Requirement:** <FR-xx dari PRD.md, atau `-` untuk test, hygiene, dokumen>
- **Tier:** 0 (trivial/router) | 1 (standard) | 2 (risiko tinggi: auth/security/migration/logika inti)
- **Execution:** direct | isolated (<alasan satu baris: sekuensial/bersih vs paralel/konflik/fresh-deps, W-10>)
- **Executor:** router | worker | tester (lalu reviewer)
- **Model:** (default subagent dari `WORKFLOW.md`; tulis hanya kalau berbeda, dengan alasannya)
- **Budget:** maxTurns = batas agent (tester/worker 40, reviewer 30), target sekitar 60%; laporan paling lambat di tool call (batas - 8); retry maksimal 2 (W-07)
- **Status:** Ready | In progress | Review | Verified | Merged | Done | Blocked
- **Blocked by:** -
- **Test depth:** (satu baris: mengapa test baru perlu atau tidak, W-06)

## Goal
Satu paragraf singkat: permintaan pemilik yang dirapikan (apa yang harus berbeda setelah ticket ini, dan mengapa). Jaga tetap ramping tanpa mengatur detail implementasi secara berlebihan (W-11).

## Context
Hanya yang dibutuhkan agent: path file dan rentang baris yang sempit, path file referensi visual/dokumen (dengan catatan 1 baris niat pemilik) agar `worker` dan `reviewer` memeriksanya langsung, jebakan relevan dari `AGENTS.md`, rujukan `DECISIONS.md`, dan path file eksak `<repo-root>/.vault-cache/<domain>/<rule>.md` (maksimal 2 sampai 3, tanpa diringkas) bila Agent Vault eksternal dikonfigurasi (dokumen project selalu menang atas aturan vault, W-11). Subagent tidak melihat percakapan.

## Allow
Satu glob per baris dalam backtick (relatif terhadap root repo). Apa pun di luar daftar ini adalah pelanggaran bagi `tools/guard.sh`.
- `src/example.ts`
- `src/example.test.ts`

Checklist router sebelum dispatch:
- [ ] Setiap file output (screenshot, laporan, file yang dibuat ulang oleh dev server) ada di Allow.
- [ ] Ticket E2E: Report harus menunjukkan bukti merah untuk setiap assertion baru.
- [ ] Reviewer sesuai tingkat risiko di `WORKFLOW.md` (`inherit` / Gemini 4 Neon, `flash` / Gemini 4 Hydrogen, atau tidak ada).
- [ ] Ticket schema/migration (Tier 2): DB test terpisah terverifikasi, cek rollback/down ada di Verify, file schema canonical masuk Allow.

## Forbidden
- Jangan membuka atau menyalin `.env`.
- Jangan menghapus atau melemahkan test.
- Temuan lain: tulis di Report sebagai kandidat Inbox, jangan dikerjakan.

## Verify
Setiap baris dijalankan di workspace yang ditugaskan lewat `bash tools/verify.sh`. Exit 0 = lulus.
```verify
{{DEFAULT_VERIFY}}
```

## Report (diisi agent, maksimal 40 baris)
- Ringkasan diff:
- Output verify:
- Temuan Inbox:
- Kandidat vault inbox (hanya untuk kesalahan berulang lintas project, opsional):
- Mutation/red-green (logika auth/keamanan):
- Bukti merah per assertion E2E baru (ticket E2E):

## Router result
- guard:
- verify (dijalankan ulang router):
- reviewer:
- Merge:

