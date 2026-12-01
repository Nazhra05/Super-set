# ARCHITECTURE.md: batas teknis untuk {{PROJECT_NAME}}

Terakhir diperbarui: {{SETUP_DATE}}. Sengaja pendek (W-09). Dokumen ini mengunci **bagaimana bagian-bagian saling terhubung** antara `PRD.md` (apa dan mengapa) dan `tickets/` (implementasi per task). Tidak ada angka status di sini.

Kontrak arsitektur berubah hanya dengan persetujuan pemilik, dan setiap perubahan mendapat satu baris di History (serta entri `D-xx` di `DECISIONS.md` bila melibatkan kompromi). Hal yang belum diputuskan ditulis `TBD (lihat DECISIONS.md)` dan tidak boleh dikarang agent.

## 1. Module and layer map
Struktur folder dan batas tanggung jawab (layer mana boleh bergantung pada layer mana).
{{ARCH_MODULES}}

## 2. Core data model and canonical schema
Entitas utama, kepemilikan data, dan lokasi schema canonical / migration (`SOURCE_OF_TRUTH`).
{{ARCH_DATA_MODEL}}

## 3. API contracts and error convention
Bentuk endpoint atau perintah, format response envelope, format error standar, dan aturan versioning (atau `Tidak berlaku`).
{{ARCH_API_CONTRACTS}}

## 4. Auth and RBAC boundaries
Mekanisme autentikasi (session, token, API key) dan layer pasti tempat otorisasi serta isolasi tenant ditegakkan.
{{ARCH_AUTH_RBAC}}

## 5. Non-negotiable constraints
Aturan teknis keras yang wajib dipatuhi setiap ticket (misalnya batas performa, batas API eksternal, larangan import antar layer, atau pemisahan database).
{{ARCH_CONSTRAINTS}}

## 6. History
{{ARCH_HISTORY}}
