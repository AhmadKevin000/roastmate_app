-- Bahan tambahan resep user (C).
-- Sudah dijalankan manual di Supabase SQL Editor (kolomnya live).
-- File ini jejak kanonik di repo, BUKAN untuk dijalankan ulang otomatis.
--
-- Bentuk isi: [{"name": "Susu UHT", "amount": 150, "unit": "ml"}]
--   - name    wajib non-kosong
--   - amount  numerik opsional
--   - unit    opsional (g, ml, sdm, sdt, buah, ...)
--   - kosong = '[]', tidak pernah NULL

alter table public.user_brew_recipes
  add column if not exists ingredients jsonb not null default '[]'::jsonb;

-- Jaga bentuk: hanya array (bukan objek/string). Idempotent — aman diulang.
do $$
begin
  alter table public.user_brew_recipes
    add constraint user_brew_recipes_ingredients_is_array
    check (jsonb_typeof(ingredients) = 'array');
exception
  when duplicate_object then null;
end $$;