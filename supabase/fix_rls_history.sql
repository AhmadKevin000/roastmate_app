-- ============================================================
-- DIAGNOSIS + PERBAIKAN RLS untuk kasus "riwayat tampil mock"
-- (data masuk ke Supabase, tapi getHistory gagal di app)
--
-- Cara pakai: jalankan BAGIAN 1 dulu (read-only, aman). Kirim
-- hasilnya ke agent / cek sendiri. Kalau BAGIAN 1 menunjukkan
-- RLS belum aktif atau policy belum ada, jalankan BAGIAN 2.
--
-- Tempat: Supabase Dashboard → SQL Editor (koneksi ke project
-- yang dipakai app, bukan project lain).
-- ============================================================


-- ============================================================
-- BAGIAN 1 — DIAGNOSIS (read-only, tidak mengubah apa pun)
-- ============================================================

-- 1a. RLS aktif atau tidak di kelima tabel sync?
--     Harapannya semua 'true'. Kalau ada 'false' → itulah masalah.
select relname as tabel,
       relrowsecurity as rls_aktif
from pg_class
where relname in ('analyses', 'analysis_defects', 'recommendations',
                  'user_brew_recipes', 'deleted_records')
  and relnamespace = 'public'::regnamespace
order by relname;

-- 1b. Policy apa saja yang terdaftar untuk tabel-tabel itu?
--     Harapannya tiap tabel punya minimal satu policy dengan
--     qual yang memuat auth.uid() = user_id.
select tablename,
       policyname,
       cmd,
       qual,
       with_check
from pg_policies
where schemaname = 'public'
  and tablename in ('analyses', 'analysis_defects', 'recommendations',
                    'user_brew_recipes', 'deleted_records')
order by tablename, policyname;

-- 1c. Apakah personal_rating ada di tabel analyses?
--     Repository membaca kolom ini; kalau tidak ada, *_toHistory* melewatkan
--     null (tidak error), tapi kalau UI butuh kolom itu eksplisit bisa 42703.
select column_name, data_type
from information_schema.columns
where table_schema = 'public'
  and table_name = 'analyses'
  and column_name in ('personal_rating', 'personal_rating_note');

-- 1d. Berapa baris riwayat milik user yang sedang login?
--     Jalankan DARI APP (bukan SQL Editor) supaya auth.uid() terisi.
--     Kalau ini return 0 padahal SQL Editor menampilkan baris →
--     user_id di baris itu bukan user yang sedang login di app.
select count(*) as riwayat_saya
from analyses
where user_id = (select auth.uid());

-- 1e. user_id mana saja yang punya baris? (bandingkan dengan akun app-mu)
select user_id, count(*) as jumlah
from analyses
group by user_id
order by jumlah desc;


-- ============================================================
-- BAGIAN 2 — PERBAIKAN (idempoten; hanya jalankan kalau BAGIAN 1
-- menunjukkan RLS/policy hilang). Sumber: docs/DATABASE_SCHEMA.md
-- bagian "Row Level Security (wajib)" (D-29).
-- ============================================================

-- 2a. Aktifkan RLS di semua tabel sync (idempoten).
alter table analyses          enable row level security;
alter table analysis_defects  enable row level security;
alter table recommendations   enable row level security;
alter table user_brew_recipes enable row level security;
alter table deleted_records   enable row level security;

-- 2b. Policy "pemilik bisa akses barisnya sendiri" (idempoten).
drop policy if exists "own rows all" on analyses;
create policy "own rows all" on analyses
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "own rows all" on analysis_defects;
create policy "own rows all" on analysis_defects
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "own rows all" on recommendations;
create policy "own rows all" on recommendations
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "own rows all" on user_brew_recipes;
create policy "own rows all" on user_brew_recipes
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- deleted_records sudah punya policy di migration 0002; drop-create ulang
-- di sini hanya kalau BAGIAN 1b menunjukkan policy-nya memang hilang.
-- drop policy if exists "own tombstones" on deleted_records;
-- create policy "own tombstones" on deleted_records
--   for all to authenticated
--   using ((select auth.uid()) = user_id)
--   with check ((select auth.uid()) = user_id);

-- 2c. (Opsional tapi disarankan) tambahkan kolom rating bila belum ada —
--     repository membaca dua kolom ini di _toHistory.
alter table analyses
  add column if not exists personal_rating      integer;
alter table analyses
  add column if not exists personal_rating_note text;
