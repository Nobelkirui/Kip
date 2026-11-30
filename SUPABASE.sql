-- ═══════════════════════════════════════════════════════════════
-- KipExperiencing — URGENT FIX — Run this NOW in Supabase SQL Editor
-- Supabase Dashboard → SQL Editor → New Query → paste → Run
-- ═══════════════════════════════════════════════════════════════

-- STEP 1: CREATE TABLES (safe — skips if they already exist)
-- ─────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS events (
  id         uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  name       text NOT NULL,
  date       date NOT NULL,
  time       text,
  venue      text,
  type       text DEFAULT 'In-Person',
  day        text DEFAULT 'Weekend',
  cat        text DEFAULT 'Trivia',
  price      text,
  img        text,
  created_at timestamptz DEFAULT now()
);
CREATE TABLE IF NOT EXISTS gallery (
  id         uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  url        text NOT NULL,
  cap        text,
  created_at timestamptz DEFAULT now()
);
CREATE TABLE IF NOT EXISTS blog (
  id         uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  title      text NOT NULL,
  tag        text,
  emoji      text,
  exc        text,
  img        text,
  date       date DEFAULT CURRENT_DATE,
  created_at timestamptz DEFAULT now()
);
CREATE TABLE IF NOT EXISTS merch (
  id          uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  name        text NOT NULL,
  price       text,
  description text,
  link        text,
  img         text,
  created_at  timestamptz DEFAULT now()
);
CREATE TABLE IF NOT EXISTS tickets (
  id          uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  name        text NOT NULL,
  event_name  text,
  price       text,
  url         text,
  description text,
  created_at  timestamptz DEFAULT now()
);
CREATE TABLE IF NOT EXISTS logos (
  id         uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  url        text NOT NULL,
  label      text,
  months     integer[],
  created_at timestamptz DEFAULT now()
);
CREATE TABLE IF NOT EXISTS subscribers (
  id         uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  email      text UNIQUE NOT NULL,
  created_at timestamptz DEFAULT now()
);
CREATE TABLE IF NOT EXISTS settings (
  id         uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  key        text UNIQUE NOT NULL,
  value      text,
  updated_at timestamptz DEFAULT now()
);

-- STEP 2: SEED SETTINGS ROWS (critical — without these saves silently fail)
-- ─────────────────────────────────────────────────────────────────────────
INSERT INTO settings (key, value) VALUES
  ('hero_media',    '{"url":"","type":"image"}'),
  ('profile_photo', '')
ON CONFLICT (key) DO NOTHING;

-- STEP 3: DISABLE RLS TEMPORARILY SO PUBLIC CAN READ EVERYTHING
-- (This is the most likely reason the live site shows empty content)
-- ─────────────────────────────────────────────────────────────────
ALTER TABLE events      DISABLE ROW LEVEL SECURITY;
ALTER TABLE gallery     DISABLE ROW LEVEL SECURITY;
ALTER TABLE blog        DISABLE ROW LEVEL SECURITY;
ALTER TABLE merch       DISABLE ROW LEVEL SECURITY;
ALTER TABLE tickets     DISABLE ROW LEVEL SECURITY;
ALTER TABLE logos       DISABLE ROW LEVEL SECURITY;
ALTER TABLE settings    DISABLE ROW LEVEL SECURITY;
ALTER TABLE subscribers DISABLE ROW LEVEL SECURITY;

-- STEP 4: DROP ANY BROKEN RLS POLICIES THAT MAY EXIST
-- ─────────────────────────────────────────────────────
DO $$ DECLARE
  r RECORD;
BEGIN
  FOR r IN SELECT schemaname, tablename, policyname
           FROM pg_policies
           WHERE schemaname = 'public'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON %I.%I',
                   r.policyname, r.schemaname, r.tablename);
  END LOOP;
END $$;

-- STEP 5: RE-ENABLE RLS WITH CORRECT POLICIES
-- ─────────────────────────────────────────────
ALTER TABLE events      ENABLE ROW LEVEL SECURITY;
ALTER TABLE gallery     ENABLE ROW LEVEL SECURITY;
ALTER TABLE blog        ENABLE ROW LEVEL SECURITY;
ALTER TABLE merch       ENABLE ROW LEVEL SECURITY;
ALTER TABLE tickets     ENABLE ROW LEVEL SECURITY;
ALTER TABLE logos       ENABLE ROW LEVEL SECURITY;
ALTER TABLE settings    ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscribers ENABLE ROW LEVEL SECURITY;

-- Allow ANYONE (including anonymous visitors) to read all tables
CREATE POLICY "anon_read" ON events      FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "anon_read" ON gallery     FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "anon_read" ON blog        FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "anon_read" ON merch       FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "anon_read" ON tickets     FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "anon_read" ON logos       FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "anon_read" ON settings    FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "anon_read" ON subscribers FOR SELECT TO anon, authenticated USING (true);

-- Allow ANYONE to INSERT into subscribers (newsletter signup from public site)
CREATE POLICY "anon_insert_subs" ON subscribers FOR INSERT TO anon, authenticated WITH CHECK (true);

-- Allow ANYONE to write to all tables (needed because admin uses anon key)
-- NOTE: If you want to restrict this later, enable Supabase Auth and change
-- these to: TO authenticated USING (auth.role() = 'authenticated')
CREATE POLICY "anon_write" ON events   FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "anon_write" ON gallery  FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "anon_write" ON blog     FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "anon_write" ON merch    FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "anon_write" ON tickets  FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "anon_write" ON logos    FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "anon_write" ON settings FOR ALL TO anon, authenticated USING (true) WITH CHECK (true);

-- STEP 6: STORAGE BUCKET POLICIES
-- ─────────────────────────────────
-- First create bucket named "kip-images" as PUBLIC in Supabase Dashboard
-- Storage → New Bucket → name: kip-images → Public: ON → Create
-- Then run:
DROP POLICY IF EXISTS "public_read_storage" ON storage.objects;
DROP POLICY IF EXISTS "anon_upload" ON storage.objects;

CREATE POLICY "public_read_storage" ON storage.objects
  FOR SELECT TO public USING (bucket_id = 'kip-images');

CREATE POLICY "anon_upload" ON storage.objects
  FOR INSERT TO anon, authenticated
  WITH CHECK (bucket_id = 'kip-images');

-- STEP 7: ENABLE REALTIME ON ALL TABLES
-- ──────────────────────────────────────
-- Run these one at a time if any fail:
ALTER PUBLICATION supabase_realtime ADD TABLE events;
ALTER PUBLICATION supabase_realtime ADD TABLE gallery;
ALTER PUBLICATION supabase_realtime ADD TABLE blog;
ALTER PUBLICATION supabase_realtime ADD TABLE merch;
ALTER PUBLICATION supabase_realtime ADD TABLE tickets;
ALTER PUBLICATION supabase_realtime ADD TABLE logos;
ALTER PUBLICATION supabase_realtime ADD TABLE settings;

-- ═══════════════════════════════════════════════════════════════
-- DONE. The live site should now show all content.
-- If events still don't show, check Supabase → Table Editor → events
-- and confirm the rows are there.
-- ═══════════════════════════════════════════════════════════════
