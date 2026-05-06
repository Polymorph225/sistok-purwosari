# 📋 PANDUAN INSTALASI & DEPLOY
# SiStok Obat — Puskesmas Purwosari, Bojonegoro
# Stack: React + Vite → Vercel (Frontend) + Supabase (Backend/DB)
# Estimasi waktu: 30–45 menit

================================================================
TAHAP 1 — SETUP SUPABASE (Database & Auth)
================================================================

1.1  Buka https://supabase.com dan login dengan akun Anda.

1.2  Klik "New Project":
     - Organization : pilih org Anda
     - Name         : sistok-purwosari
     - Database Pass: buat password kuat (simpan baik-baik!)
     - Region       : Southeast Asia (Singapore)
     - Klik "Create new project" → tunggu ~2 menit

1.3  Jalankan Schema Database:
     - Di sidebar kiri klik "SQL Editor"
     - Klik "New Query"
     - Copy seluruh isi file: supabase_schema.sql
     - Paste ke editor, klik "Run" (▶)
     - Pastikan tidak ada error merah

1.4  Jalankan RPC Function:
     - Klik "New Query" lagi
     - Copy seluruh isi file: supabase_rpc.sql
     - Paste dan klik "Run"

1.5  Konfigurasi Auth Email:
     - Sidebar → Authentication → Providers
     - Pastikan "Email" sudah ON
     - Sidebar → Authentication → Email Templates
     - Sesuaikan template email (opsional, sudah ada default)

1.6  Konfigurasi URL Auth:
     - Sidebar → Authentication → URL Configuration
     - Site URL    : https://sistok-purwosari.vercel.app (isi nanti setelah deploy)
     - Redirect URLs: tambahkan https://sistok-purwosari.vercel.app/**

1.7  Ambil API Keys:
     - Sidebar → Project Settings → API
     - Salin: "Project URL"  → ini VITE_SUPABASE_URL
     - Salin: "anon public"  → ini VITE_SUPABASE_ANON_KEY
     ⚠ JANGAN bagikan "service_role" key kepada siapapun!

================================================================
TAHAP 2 — SETUP PROJECT LOKAL
================================================================

2.1  Pastikan Node.js sudah terinstall:
     - Buka terminal/command prompt
     - Ketik: node --version
     - Harus muncul v18.x.x atau lebih baru
     - Jika belum ada, download di: https://nodejs.org (pilih LTS)

2.2  Download kode proyek:
     Pilih salah satu cara:
     
     A) Via GitHub (Direkomendasikan):
        - Buat repository baru di https://github.com/new
        - Nama: sistok-purwosari
        - Visibility: PRIVATE (⚠ penting untuk keamanan!)
        - Upload semua file dari folder ini ke repository tersebut
     
     B) Langsung di komputer:
        - Ekstrak semua file ke folder: D:\sistok-purwosari\ (Windows)
          atau ~/sistok-purwosari/ (Mac/Linux)

2.3  Buat file environment:
     - Di dalam folder proyek, buat file baru: .env.local
     - Isi dengan (ganti nilai dari Supabase):

       VITE_SUPABASE_URL=https://xxxxxxxxxxxxxxxx.supabase.co
       VITE_SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.xxxxx

     ⚠ File .env.local TIDAK boleh di-upload ke GitHub (sudah ada di .gitignore)

2.4  Install dependencies:
     - Buka terminal di dalam folder proyek
     - Ketik: npm install
     - Tunggu hingga selesai (~1 menit)

2.5  Jalankan lokal untuk test:
     - Ketik: npm run dev
     - Buka browser: http://localhost:5173
     - Aplikasi seharusnya muncul (halaman login)

================================================================
TAHAP 3 — BUAT AKUN DEVELOPER (Super Admin)
================================================================

3.1  Dengan aplikasi berjalan di localhost, buka http://localhost:5173/register

3.2  Isi form pendaftaran:
     - Puskesmas: Puskesmas Purwosari
     - Nama     : [Nama Anda sebagai Developer]
     - Email    : [email Anda]
     - Password : [minimal 8 karakter + huruf kapital + angka + simbol]

3.3  Cek email → klik link konfirmasi dari Supabase

3.4  Set akun Anda sebagai Developer di Supabase:
     - Buka Supabase → SQL Editor → New Query
     - Jalankan (ganti email Anda):

       UPDATE profiles
         SET role = 'developer', status = 'active'
         WHERE email = 'email.anda@gmail.com';

3.5  Login ke aplikasi → Anda sekarang punya akses penuh sebagai Developer!

================================================================
TAHAP 4 — DEPLOY KE VERCEL (Gratis)
================================================================

4.1  Pastikan kode sudah ada di GitHub (private repository).

4.2  Buka https://vercel.com dan login dengan akun GitHub Anda.

4.3  Klik "Add New Project":
     - Pilih repository: sistok-purwosari
     - Framework Preset: Vite (otomatis terdeteksi)
     - Root Directory  : ./ (biarkan default)

4.4  Tambahkan Environment Variables (PENTING!):
     - Klik "Environment Variables"
     - Tambahkan:
       Name : VITE_SUPABASE_URL
       Value: https://xxxxxxxx.supabase.co
       
       Name : VITE_SUPABASE_ANON_KEY  
       Value: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.xxxxx
     
     - Klik "Add" untuk setiap variable

4.5  Klik "Deploy" → tunggu ~2 menit
     - Setelah selesai, Vercel memberi URL seperti:
       https://sistok-purwosari.vercel.app

4.6  Update URL di Supabase:
     - Kembali ke Supabase → Authentication → URL Configuration
     - Site URL    : https://sistok-purwosari.vercel.app
     - Redirect URLs: https://sistok-purwosari.vercel.app/**
     - Klik Save

4.7  Test aplikasi di URL Vercel → selesai! 🎉

================================================================
TAHAP 5 — VERIFIKASI & TEST AKHIR
================================================================

Checklist setelah deploy:

[ ] Halaman login muncul dengan tampilan yang benar
[ ] Registrasi akun baru berfungsi dan email terkirim
[ ] Login dengan akun developer berhasil
[ ] Dashboard menampilkan data (walaupun kosong)
[ ] Tambah obat baru berfungsi
[ ] Catat penerimaan berfungsi
[ ] Catat pengeluaran berfungsi (cek validasi stok)
[ ] Notifikasi stok kritis muncul
[ ] Log aktivitas tercatat
[ ] Halaman Manajemen User hanya bisa diakses developer
[ ] Logout berfungsi

================================================================
CARA MENAMBAH PUSKESMAS BARU (Developer)
================================================================

Jika suatu saat Puskesmas Bojonegoro atau lainnya ingin bergabung:

1. Buka Supabase → SQL Editor → jalankan:
   INSERT INTO puskesmas (kode, nama, kecamatan, alamat, telepon)
   VALUES ('PKM-02', 'Puskesmas Bojonegoro', 'Bojonegoro', 'Alamat', 'Telp');

2. Edit file src/pages/RegisterPage.jsx:
   Tambahkan ke array PUSKESMAS_AKTIF:
   { kode: 'PKM-02', nama: 'Puskesmas Bojonegoro' },

3. Push ke GitHub → Vercel akan auto-redeploy.

4. Operator puskesmas baru daftar via halaman Register.

5. Anda approve akun dari halaman Manajemen User.

================================================================
ESTIMASI BIAYA (SEMUA GRATIS!)
================================================================

Supabase Free Plan  : 500MB database, 50.000 auth users, email OTP
Vercel Free Plan    : unlimited deployments, 100GB bandwidth/bulan
GitHub Free         : unlimited private repos

Cukup untuk puskesmas skala kecil-menengah.
Jika traffic besar, upgrade Supabase Pro ($25/bln).

================================================================
KONTAK & SUPPORT
================================================================

Jika ada error saat instalasi:
1. Cek Console browser (F12 → Console tab)
2. Cek Supabase Dashboard → Logs → API Logs
3. Cek Vercel → Deployments → klik deployment terakhir → lihat logs

================================================================
