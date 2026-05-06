-- ============================================================
-- Jalankan di SQL Editor SETELAH schema utama
-- RPC: create_transaksi (atomik: insert + update stok)
-- ============================================================

CREATE OR REPLACE FUNCTION create_transaksi(
  p_puskesmas_id  UUID,
  p_obat_id       UUID,
  p_tipe          transaksi_type,
  p_jumlah        INTEGER,
  p_no_dokumen    TEXT DEFAULT NULL,
  p_tujuan        TEXT DEFAULT NULL,
  p_keterangan    TEXT DEFAULT NULL,
  p_tanggal_exp   DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_obat          obat%ROWTYPE;
  v_stok_sebelum  INTEGER;
  v_stok_sesudah  INTEGER;
  v_transaksi_id  UUID;
  v_profile       profiles%ROWTYPE;
BEGIN
  -- Ambil data profil user yang sedang login
  SELECT * INTO v_profile FROM profiles WHERE id = auth.uid();
  IF v_profile.status != 'active' THEN
    RAISE EXCEPTION 'Akun tidak aktif. Hubungi administrator.';
  END IF;

  -- Kunci baris obat untuk update (mencegah race condition)
  SELECT * INTO v_obat FROM obat WHERE id = p_obat_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Obat tidak ditemukan.';
  END IF;

  -- Validasi puskesmas ownership
  IF v_profile.role != 'developer' AND v_obat.puskesmas_id != v_profile.puskesmas_id THEN
    RAISE EXCEPTION 'Akses ditolak: bukan obat milik puskesmas Anda.';
  END IF;

  v_stok_sebelum := v_obat.stok;

  -- Hitung stok baru
  IF p_tipe = 'masuk' THEN
    v_stok_sesudah := v_stok_sebelum + p_jumlah;
    IF p_tanggal_exp IS NOT NULL THEN
      UPDATE obat SET tanggal_exp = p_tanggal_exp WHERE id = p_obat_id;
    END IF;
  ELSIF p_tipe = 'keluar' THEN
    v_stok_sesudah := v_stok_sebelum - p_jumlah;
    IF v_stok_sesudah < 0 THEN
      RAISE EXCEPTION 'Stok tidak mencukupi. Stok saat ini: % %', v_stok_sebelum, v_obat.satuan;
    END IF;
  END IF;

  -- Update stok obat
  UPDATE obat
    SET stok = v_stok_sesudah, updated_at = NOW()
    WHERE id = p_obat_id;

  -- Insert transaksi
  INSERT INTO transaksi (
    puskesmas_id, obat_id, tipe, jumlah,
    stok_sebelum, stok_sesudah,
    no_dokumen, tujuan, keterangan, tanggal_exp, created_by
  ) VALUES (
    p_puskesmas_id, p_obat_id, p_tipe, p_jumlah,
    v_stok_sebelum, v_stok_sesudah,
    p_no_dokumen, p_tujuan, p_keterangan, p_tanggal_exp, auth.uid()
  )
  RETURNING id INTO v_transaksi_id;

  -- Audit log
  INSERT INTO audit_log (user_id, puskesmas_id, action, table_name, record_id, new_data)
  VALUES (
    auth.uid(), p_puskesmas_id,
    p_tipe || '_obat: ' || v_obat.nama || ' (' || p_jumlah || ' ' || v_obat.satuan || ')',
    'transaksi', v_transaksi_id,
    jsonb_build_object('obat', v_obat.nama, 'jumlah', p_jumlah, 'stok_sesudah', v_stok_sesudah)
  );

  -- Auto notifikasi jika stok kritis
  IF p_tipe = 'keluar' AND v_stok_sesudah <= v_obat.stok_minimal * 0.3 THEN
    INSERT INTO notifikasi (puskesmas_id, user_id, judul, pesan, tipe)
    VALUES (
      p_puskesmas_id, auth.uid(),
      '⚠ Stok Kritis: ' || v_obat.nama,
      'Stok ' || v_obat.nama || ' tersisa ' || v_stok_sesudah || ' ' || v_obat.satuan || '. Segera lakukan pemesanan.',
      'danger'
    );
  ELSIF p_tipe = 'keluar' AND v_stok_sesudah <= v_obat.stok_minimal THEN
    INSERT INTO notifikasi (puskesmas_id, user_id, judul, pesan, tipe)
    VALUES (
      p_puskesmas_id, auth.uid(),
      'Stok Rendah: ' || v_obat.nama,
      'Stok ' || v_obat.nama || ' tersisa ' || v_stok_sesudah || ' ' || v_obat.satuan || ' (di bawah minimum).',
      'warning'
    );
  END IF;

  RETURN jsonb_build_object(
    'transaksi_id', v_transaksi_id,
    'stok_sebelum', v_stok_sebelum,
    'stok_sesudah', v_stok_sesudah
  );
END;
$$;
