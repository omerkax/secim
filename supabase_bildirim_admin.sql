-- Yalova İMO Seçim: bildirim + admin log tabloları
-- Supabase Dashboard → SQL Editor → bu dosyayı çalıştırın

-- Aktivite logları (tüm kullanıcı işlemleri)
CREATE TABLE IF NOT EXISTS activity_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  kullanici TEXT NOT NULL,
  aksiyon TEXT NOT NULL,
  uye_id BIGINT,
  uye_ad TEXT,
  hedef_kullanici TEXT,
  detay JSONB DEFAULT '{}'::jsonb
);

CREATE INDEX IF NOT EXISTS idx_activity_logs_created ON activity_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_activity_logs_kullanici ON activity_logs (kullanici);
CREATE INDEX IF NOT EXISTS idx_activity_logs_aksiyon ON activity_logs (aksiyon);
CREATE INDEX IF NOT EXISTS idx_activity_logs_uye_ad ON activity_logs (uye_ad);

-- Zimmet arama / randevu takibi
CREATE TABLE IF NOT EXISTS arama_kayitlari (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  uye_id BIGINT NOT NULL REFERENCES uyeler(id) ON DELETE CASCADE,
  gorevli TEXT NOT NULL,
  son_arama_at TIMESTAMPTZ,
  sonraki_arama_at TIMESTAMPTZ,
  randevu_at TIMESTAMPTZ,
  randevu_not TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE (uye_id, gorevli)
);

CREATE INDEX IF NOT EXISTS idx_arama_gorevli ON arama_kayitlari (gorevli);
CREATE INDEX IF NOT EXISTS idx_arama_sonraki ON arama_kayitlari (sonraki_arama_at);
CREATE INDEX IF NOT EXISTS idx_arama_randevu ON arama_kayitlari (randevu_at);

-- Oturum süresi takibi
CREATE TABLE IF NOT EXISTS oturumlar (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  kullanici TEXT NOT NULL,
  baslangic TIMESTAMPTZ NOT NULL DEFAULT now(),
  son_aktivite TIMESTAMPTZ NOT NULL DEFAULT now(),
  bitis TIMESTAMPTZ,
  toplam_saniye INT DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_oturumlar_kullanici ON oturumlar (kullanici);

-- RLS: anon key ile okuma/yazma (seçim günü operasyonel)
ALTER TABLE activity_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE arama_kayitlari ENABLE ROW LEVEL SECURITY;
ALTER TABLE oturumlar ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "activity_logs_anon_all" ON activity_logs;
CREATE POLICY "activity_logs_anon_all" ON activity_logs FOR ALL TO anon USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "arama_kayitlari_anon_all" ON arama_kayitlari;
CREATE POLICY "arama_kayitlari_anon_all" ON arama_kayitlari FOR ALL TO anon USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "oturumlar_anon_all" ON oturumlar;
CREATE POLICY "oturumlar_anon_all" ON oturumlar FOR ALL TO anon USING (true) WITH CHECK (true);

-- Giriş yapabilen görevliler (admin panelden yönetilir)
CREATE TABLE IF NOT EXISTS gorevliler (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ad TEXT NOT NULL UNIQUE,
  rol TEXT NOT NULL DEFAULT 'temsilci' CHECK (rol IN ('temsilci', 'sandik')),
  aktif BOOLEAN NOT NULL DEFAULT true,
  geldi_yetkisi BOOLEAN NOT NULL DEFAULT false,
  durum_yetkisi BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Ayrı yetkiler (admin panelden anlık verilir / alınır)
ALTER TABLE gorevliler ADD COLUMN IF NOT EXISTS geldi_yetkisi BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE gorevliler ADD COLUMN IF NOT EXISTS durum_yetkisi BOOLEAN NOT NULL DEFAULT false;
-- Eski tek sütun varsa taşı
ALTER TABLE gorevliler ADD COLUMN IF NOT EXISTS oy_yetkisi BOOLEAN NOT NULL DEFAULT false;
UPDATE gorevliler SET geldi_yetkisi = true, durum_yetkisi = true
  WHERE oy_yetkisi = true AND (geldi_yetkisi = false OR durum_yetkisi = false);

CREATE INDEX IF NOT EXISTS idx_gorevliler_aktif ON gorevliler (aktif, ad);

ALTER TABLE gorevliler ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "gorevliler_anon_all" ON gorevliler;
CREATE POLICY "gorevliler_anon_all" ON gorevliler FOR ALL TO anon USING (true) WITH CHECK (true);

-- İlk kurulum: mevcut liste (tablo boşsa)
INSERT INTO gorevliler (ad, rol) VALUES
  ('HASAN SESLİ', 'temsilci'),
  ('SAMET KABAŞ', 'temsilci'),
  ('SEFA ÇELİK', 'temsilci'),
  ('FEYZİ DENİZ', 'temsilci'),
  ('FUAT BALCI', 'temsilci'),
  ('SALİHA ERKOÇ', 'temsilci'),
  ('MELİH YILMAZ', 'temsilci'),
  ('UFUK YALÇIN', 'temsilci'),
  ('AHMET URHAN', 'temsilci'),
  ('ÖMER KAYA', 'temsilci'),
  ('AYDIN DEMİREL', 'temsilci'),
  ('ÖMER POLAT', 'temsilci'),
  ('VEYSEL YILDIZ', 'temsilci'),
  ('KARTAL KAYA', 'temsilci'),
  ('MEHMET ÇETİK', 'temsilci'),
  ('FERHAT DOĞAN', 'temsilci'),
  ('FIRAT ŞENEL', 'temsilci'),
  ('HÜSEYİN EMİN GÜNEŞ', 'temsilci'),
  ('MURAT DÖNMEZ', 'temsilci'),
  ('MUSTAFA YALÇIN', 'temsilci'),
  ('TUFAN BİLGİÇ', 'temsilci'),
  ('SANDIK GÖREVLİSİ', 'sandik')
ON CONFLICT (ad) DO NOTHING;

-- İlk kurulum: varsayılan yetkili (admin panelden değiştirilebilir)
UPDATE gorevliler SET geldi_yetkisi = true, durum_yetkisi = true WHERE ad = 'ÖMER KAYA';

-- Üye: gelmeyecek işareti
ALTER TABLE uyeler ADD COLUMN IF NOT EXISTS gelmeyecek BOOLEAN DEFAULT false;
ALTER TABLE uyeler ADD COLUMN IF NOT EXISTS gelmeyecek_not TEXT;
ALTER TABLE uyeler ADD COLUMN IF NOT EXISTS gelmeyecek_isaretleyen TEXT;
ALTER TABLE uyeler ADD COLUMN IF NOT EXISTS gelmeyecek_zaman TIMESTAMPTZ;

-- Herkesin gördüğü takım bildirim akışı
CREATE TABLE IF NOT EXISTS genel_bildirimler (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  kullanici TEXT NOT NULL,
  tip TEXT NOT NULL DEFAULT 'gelmeyecek',
  uye_id BIGINT,
  uye_ad TEXT,
  mesaj TEXT NOT NULL,
  detay JSONB DEFAULT '{}'::jsonb
);

CREATE INDEX IF NOT EXISTS idx_genel_bildirim_created ON genel_bildirimler (created_at DESC);

ALTER TABLE genel_bildirimler ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "genel_bildirimler_anon_all" ON genel_bildirimler;
CREATE POLICY "genel_bildirimler_anon_all" ON genel_bildirimler FOR ALL TO anon USING (true) WITH CHECK (true);

-- Seçim sonucu (admin: kazandık / kaybettik) — tek satır
CREATE TABLE IF NOT EXISTS secim_durum (
  id INT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  guncelleme TIMESTAMPTZ NOT NULL DEFAULT now(),
  sonuc TEXT CHECK (sonuc IS NULL OR sonuc IN ('kazandik', 'kaybettik')),
  sonuc_isaretleyen TEXT,
  sonuc_zaman TIMESTAMPTZ
);

INSERT INTO secim_durum (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

ALTER TABLE secim_durum ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "secim_durum_anon_all" ON secim_durum;
CREATE POLICY "secim_durum_anon_all" ON secim_durum FOR ALL TO anon USING (true) WITH CHECK (true);

-- Realtime: yenilemeden canlı senkron (21+ kullanıcı) — Supabase SQL Editor'de bir kez çalıştırın
ALTER TABLE uyeler REPLICA IDENTITY FULL;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.uyeler;
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE '%already%' AND SQLERRM NOT LIKE '%member%' THEN RAISE; END IF;
END $$;
DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.arama_kayitlari;
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE '%already%' AND SQLERRM NOT LIKE '%member%' THEN RAISE; END IF;
END $$;
DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.genel_bildirimler;
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE '%already%' AND SQLERRM NOT LIKE '%member%' THEN RAISE; END IF;
END $$;
DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.gorevliler;
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE '%already%' AND SQLERRM NOT LIKE '%member%' THEN RAISE; END IF;
END $$;
DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.secim_durum;
EXCEPTION WHEN OTHERS THEN
  IF SQLERRM NOT LIKE '%already%' AND SQLERRM NOT LIKE '%member%' THEN RAISE; END IF;
END $$;

-- uyeler: anon okuma (realtime + liste)
ALTER TABLE uyeler ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "uyeler_anon_select" ON uyeler;
CREATE POLICY "uyeler_anon_select" ON uyeler FOR SELECT TO anon USING (true);
DROP POLICY IF EXISTS "uyeler_anon_update" ON uyeler;
CREATE POLICY "uyeler_anon_update" ON uyeler FOR UPDATE TO anon USING (true) WITH CHECK (true);
