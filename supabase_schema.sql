-- ============================================================
-- SiStok Puskesmas Bojonegoro — Supabase SQL Schema
-- Jalankan di: Supabase Dashboard > SQL Editor > New Query
-- ============================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================
-- ENUM TYPES
-- ============================================================
CREATE TYPE user_role AS ENUM ('developer', 'puskesmas');
CREATE TYPE user_status AS ENUM ('pending', 'active', 'inactive');
CREATE TYPE stok_status AS ENUM ('normal', 'rendah', 'kritis');
CREATE TYPE transaksi_type AS ENUM ('masuk', 'keluar');

-- ============================================================
-- TABLE: profiles
-- Extends Supabase auth.users
-- ============================================================
CREATE TABLE profiles (
  id            UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email         TEXT NOT NULL,
  full_name     TEXT NOT NULL,
  phone         TEXT,
  role          user_role NOT NULL DEFAULT 'puskesmas',
  status        user_status NOT NULL DEFAULT 'pending',
  puskesmas_id  UUID REFERENCES puskesmas(id) ON DELETE SET NULL,
  created_at    TIMESTAMPTZ DEFAULT NOW(),
  updated_at    TIMESTAMPTZ DEFAULT NOW(),
  last_login    TIMESTAMPTZ
);

-- ============================================================
-- TABLE: puskesmas
-- ============================================================
CREATE TABLE puskesmas (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  kode        TEXT NOT NULL UNIQUE,
  nama        TEXT NOT NULL,
  kecamatan   TEXT,
  alamat      TEXT,
  telepon     TEXT,
  created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- Hanya Puskesmas Purwosari yang aktif saat ini.
-- Untuk menambah puskesmas lain, developer cukup INSERT baris baru di sini
-- lalu buat akun user dengan puskesmas_id yang sesuai.
INSERT INTO puskesmas (kode, nama, kecamatan, alamat, telepon) VALUES
  ('PKM-10', 'Puskesmas Purwosari', 'Purwosari', 'Jl. Raya Purwosari, Kec. Purwosari, Kab. Bojonegoro', '(0353) 000-0000');

-- ============================================================
-- CARA MENAMBAH PUSKESMAS BARU (Developer Only):
-- INSERT INTO puskesmas (kode, nama, kecamatan, alamat, telepon) VALUES
--   ('PKM-XX', 'Puskesmas NamaBaru', 'Kecamatan', 'Alamat', 'Telepon');
-- Lalu buat akun user via Supabase Auth / halaman Register,
-- kemudian set puskesmas_id di tabel profiles.
-- ============================================================

-- ============================================================
-- TABLE: obat
-- ============================================================
CREATE TABLE obat (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  puskesmas_id    UUID NOT NULL REFERENCES puskesmas(id) ON DELETE CASCADE,
  kode            TEXT NOT NULL,
  nama            TEXT NOT NULL,
  kategori        TEXT NOT NULL,
  satuan          TEXT NOT NULL,
  stok            INTEGER NOT NULL DEFAULT 0 CHECK (stok >= 0),
  stok_minimal    INTEGER NOT NULL DEFAULT 0,
  harga_satuan    NUMERIC(12,2) DEFAULT 0,
  tanggal_exp     DATE,
  no_batch        TEXT,
  keterangan      TEXT,
  created_at      TIMESTAMPTZ DEFAULT NOW(),
  updated_at      TIMESTAMPTZ DEFAULT NOW(),
  created_by      UUID REFERENCES profiles(id),
  UNIQUE(puskesmas_id, kode)
);

-- ============================================================
-- TABLE: transaksi
-- Riwayat semua penerimaan dan pengeluaran
-- ============================================================
CREATE TABLE transaksi (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  puskesmas_id  UUID NOT NULL REFERENCES puskesmas(id) ON DELETE CASCADE,
  obat_id       UUID NOT NULL REFERENCES obat(id) ON DELETE CASCADE,
  tipe          transaksi_type NOT NULL,
  jumlah        INTEGER NOT NULL CHECK (jumlah > 0),
  stok_sebelum  INTEGER NOT NULL,
  stok_sesudah  INTEGER NOT NULL,
  no_dokumen    TEXT,
  tujuan        TEXT,
  keterangan    TEXT,
  tanggal_exp   DATE,
  created_at    TIMESTAMPTZ DEFAULT NOW(),
  created_by    UUID REFERENCES profiles(id)
);

-- ============================================================
-- TABLE: audit_log
-- Semua aktivitas pengguna untuk keamanan
-- ============================================================
CREATE TABLE audit_log (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id       UUID REFERENCES profiles(id) ON DELETE SET NULL,
  puskesmas_id  UUID REFERENCES puskesmas(id) ON DELETE SET NULL,
  action        TEXT NOT NULL,
  table_name    TEXT,
  record_id     UUID,
  old_data      JSONB,
  new_data      JSONB,
  ip_address    TEXT,
  user_agent    TEXT,
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- TABLE: notifikasi
-- ============================================================
CREATE TABLE notifikasi (
  id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  puskesmas_id  UUID REFERENCES puskesmas(id) ON DELETE CASCADE,
  user_id       UUID REFERENCES profiles(id) ON DELETE CASCADE,
  judul         TEXT NOT NULL,
  pesan         TEXT NOT NULL,
  tipe          TEXT DEFAULT 'info', -- info, warning, danger, success
  is_read       BOOLEAN DEFAULT FALSE,
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- ============================================================
-- FUNCTIONS & TRIGGERS
-- ============================================================

-- Auto-create profile on signup
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO profiles (id, email, full_name, role, status)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', 'Pengguna Baru'),
    COALESCE(NEW.raw_user_meta_data->>'role', 'puskesmas')::user_role,
    CASE WHEN COALESCE(NEW.raw_user_meta_data->>'role', 'puskesmas') = 'developer'
         THEN 'active'::user_status
         ELSE 'pending'::user_status
    END
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- Auto-update stok_status on obat
CREATE OR REPLACE FUNCTION compute_stok_status(stok INT, stok_minimal INT)
RETURNS stok_status AS $$
BEGIN
  IF stok <= stok_minimal * 0.3 THEN RETURN 'kritis';
  ELSIF stok <= stok_minimal THEN RETURN 'rendah';
  ELSE RETURN 'normal';
  END IF;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Auto update updated_at
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN NEW.updated_at = NOW(); RETURN NEW; END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_obat_updated_at
  BEFORE UPDATE ON obat
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ============================================================
-- ROW LEVEL SECURITY (RLS)
-- ============================================================
ALTER TABLE profiles    ENABLE ROW LEVEL SECURITY;
ALTER TABLE puskesmas   ENABLE ROW LEVEL SECURITY;
ALTER TABLE obat        ENABLE ROW LEVEL SECURITY;
ALTER TABLE transaksi   ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_log   ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifikasi  ENABLE ROW LEVEL SECURITY;

-- Helper: get current user role
CREATE OR REPLACE FUNCTION get_user_role()
RETURNS user_role AS $$
  SELECT role FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- Helper: get current user puskesmas_id
CREATE OR REPLACE FUNCTION get_user_puskesmas_id()
RETURNS UUID AS $$
  SELECT puskesmas_id FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- Helper: is user active
CREATE OR REPLACE FUNCTION is_user_active()
RETURNS BOOLEAN AS $$
  SELECT status = 'active' FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- ---- PROFILES policies ----
CREATE POLICY "profiles_select_own" ON profiles
  FOR SELECT USING (id = auth.uid() OR get_user_role() = 'developer');

CREATE POLICY "profiles_update_own" ON profiles
  FOR UPDATE USING (id = auth.uid() OR get_user_role() = 'developer');

CREATE POLICY "profiles_developer_all" ON profiles
  FOR ALL USING (get_user_role() = 'developer');

-- ---- PUSKESMAS policies ----
CREATE POLICY "puskesmas_read_all" ON puskesmas
  FOR SELECT USING (auth.uid() IS NOT NULL);

CREATE POLICY "puskesmas_developer_write" ON puskesmas
  FOR ALL USING (get_user_role() = 'developer');

-- ---- OBAT policies ----
-- Puskesmas hanya bisa baca/tulis obat miliknya sendiri
CREATE POLICY "obat_puskesmas_own" ON obat
  FOR ALL USING (
    is_user_active() AND (
      get_user_role() = 'developer' OR
      puskesmas_id = get_user_puskesmas_id()
    )
  );

-- ---- TRANSAKSI policies ----
CREATE POLICY "transaksi_puskesmas_own" ON transaksi
  FOR ALL USING (
    is_user_active() AND (
      get_user_role() = 'developer' OR
      puskesmas_id = get_user_puskesmas_id()
    )
  );

-- ---- AUDIT LOG policies ----
CREATE POLICY "audit_developer_read_all" ON audit_log
  FOR SELECT USING (get_user_role() = 'developer');

CREATE POLICY "audit_puskesmas_read_own" ON audit_log
  FOR SELECT USING (
    is_user_active() AND puskesmas_id = get_user_puskesmas_id()
  );

CREATE POLICY "audit_insert_authenticated" ON audit_log
  FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

-- ---- NOTIFIKASI policies ----
CREATE POLICY "notif_own" ON notifikasi
  FOR ALL USING (
    user_id = auth.uid() OR
    (puskesmas_id = get_user_puskesmas_id() AND is_user_active()) OR
    get_user_role() = 'developer'
  );

-- ============================================================
-- INDEXES untuk performa
-- ============================================================
CREATE INDEX idx_obat_puskesmas     ON obat(puskesmas_id);
CREATE INDEX idx_transaksi_puskesmas ON transaksi(puskesmas_id);
CREATE INDEX idx_transaksi_obat     ON transaksi(obat_id);
CREATE INDEX idx_transaksi_created  ON transaksi(created_at DESC);
CREATE INDEX idx_audit_created      ON audit_log(created_at DESC);
CREATE INDEX idx_audit_user         ON audit_log(user_id);
CREATE INDEX idx_notif_user         ON notifikasi(user_id);
CREATE INDEX idx_obat_exp           ON obat(tanggal_exp);

-- ============================================================
-- VIEWS untuk laporan
-- ============================================================
CREATE OR REPLACE VIEW v_stok_kritis AS
SELECT
  o.id, o.kode, o.nama, o.stok, o.stok_minimal, o.satuan,
  o.tanggal_exp, o.puskesmas_id,
  p.nama AS nama_puskesmas,
  compute_stok_status(o.stok, o.stok_minimal) AS status,
  (o.tanggal_exp - CURRENT_DATE) AS hari_exp
FROM obat o
JOIN puskesmas p ON p.id = o.puskesmas_id
WHERE compute_stok_status(o.stok, o.stok_minimal) != 'normal'
   OR (o.tanggal_exp IS NOT NULL AND o.tanggal_exp <= CURRENT_DATE + 90);

CREATE OR REPLACE VIEW v_rekapitulasi_puskesmas AS
SELECT
  p.id AS puskesmas_id,
  p.kode, p.nama,
  COUNT(o.id) AS total_obat,
  COUNT(CASE WHEN compute_stok_status(o.stok, o.stok_minimal) = 'kritis' THEN 1 END) AS obat_kritis,
  COUNT(CASE WHEN compute_stok_status(o.stok, o.stok_minimal) = 'rendah' THEN 1 END) AS obat_rendah,
  COUNT(CASE WHEN o.tanggal_exp <= CURRENT_DATE + 90 THEN 1 END) AS mendekati_exp
FROM puskesmas p
LEFT JOIN obat o ON o.puskesmas_id = p.id
GROUP BY p.id, p.kode, p.nama
ORDER BY p.kode;

-- ============================================================
-- SETUP DEVELOPER ACCOUNT
-- Setelah signup dengan email developer Anda, jalankan ini:
-- Ganti 'developer@email.anda' dengan email Anda
-- ============================================================
-- UPDATE profiles
--   SET role = 'developer', status = 'active'
--   WHERE email = 'developer@email.anda';
