# HANDOFF: status sesi terakhir

Mulai dari sini saat membuka sesi baru. Buka Codex dari root project `{{PROJECT_ROOT}}` supaya `AGENTS.md`, `.codex/skills/`, dan `.codex/agents/` ikut termuat.
Diperbarui: {{SETUP_DATE}} (setup workflow). Jaga file ini tetap pendek (target di bawah 40 baris): ganti status lama alih-alih menumpuk riwayat sesi; riwayat ada di Done log `TODO.md` dan `git log`.

## Status saat ini (dicek dengan perintah, {{SETUP_DATE}})
{{CURRENT_STATE}}

## Langkah berikutnya
{{NEXT_STEP}}

## Cara bekerja
- Alur ticket: `WORKFLOW.md`. Router: panggil skill `router` (`$router` atau minta untuk memulai sesi router; model utama yang disarankan `{{ROUTER_MODEL}}`, lihat `WORKFLOW.md`, "Starting a router session"). Sesi diskusi atau dokumen boleh berjalan tanpa router.
- Laporan sesi untuk pemilik: `{{SESSION_REPORT_DIR}}`.

## Menunggu pemilik
{{WAITING_OWNER}}

## Belum dicek di browser
Perubahan UI yang belum dilihat di browser sungguhan. Hapus barisnya setelah dicek.

