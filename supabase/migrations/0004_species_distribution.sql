-- Revisi D-15: simpan estimasi sebaran jenis biji (`species_distribution`)
-- untuk tampilan komposisi `Mixed` di Detail Inspeksi.
--
-- Jalankan manual lewat Supabase SQL Editor (proyek ini tidak memakai
-- Supabase CLI). Aman dijalankan ulang: kolom `if not exists` + fungsi
-- di-drop lalu dibuat ulang.
--
-- Backward-compat: `p_species_dist` default NULL, jadi payload lama dari
-- antrean offline tetap diterima. Baris lama otomatis `species_distribution`
-- NULL → blok komposisi disembunyikan di UI.

alter table public.analyses
  add column if not exists species_distribution text;

-- Drop semua overload `save_analysis` lama supaya PostgREST tidak ambigu.
do $$
declare r record;
begin
  for r in
    select oid::regprocedure as sig
    from pg_proc
    where proname = 'save_analysis'
      and pronamespace = 'public'::regnamespace
  loop
    execute 'drop function ' || r.sig;
  end loop;
end $$;

create or replace function public.save_analysis(
  p_uuid            uuid,
  p_name            text,
  p_batch_name      text,
  p_batch_label     text,
  p_model_version   text,
  p_species         text,
  p_roast           text,
  p_roast_conf      double precision,
  p_roast_dist      jsonb,
  p_visible_beans   integer,
  p_defect_rate     double precision,
  p_shape_uniform   double precision,
  p_size_uniform    double precision,
  p_roast_uniform   double precision,
  p_quality_score   integer,
  p_quality_profile text,
  p_image_path      text,
  p_created_at      text,
  p_detections      jsonb,
  p_defects         jsonb,
  p_recommendation  jsonb,
  p_species_dist    jsonb default null
) returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare v_user uuid := auth.uid();
begin
  if v_user is null then
    raise exception 'not authenticated';
  end if;

  insert into public.analyses (
    uuid, user_id, name, batch_name, batch_label, model_version,
    species, roast, roast_confidence, roast_distribution,
    species_distribution, visible_beans,
    defect_rate, shape_uniformity, size_uniformity, roast_uniformity,
    quality_score, quality_profile, image_path, created_at, updated_at,
    detections
  ) values (
    p_uuid, v_user, p_name, p_batch_name, p_batch_label, p_model_version,
    p_species, p_roast, p_roast_conf, p_roast_dist::text,
    p_species_dist::text, p_visible_beans,
    p_defect_rate, p_shape_uniform, p_size_uniform, p_roast_uniform,
    p_quality_score, p_quality_profile, p_image_path, p_created_at, now(),
    p_detections
  );

  insert into public.analysis_defects (
    uuid, user_id, analysis_uuid, defect_class, count
  )
  select gen_random_uuid(), v_user, p_uuid, e->>'defect_class', (e->>'count')::int
  from jsonb_array_elements(p_defects) e;

  if p_recommendation is not null then
    insert into public.recommendations (
      uuid, user_id, analysis_uuid,
      primary_method_id, primary_recipe_id, alternative_method_id, reason
    ) values (
      gen_random_uuid(), v_user, p_uuid,
      p_recommendation->>'primary_method_id',
      p_recommendation->>'primary_recipe_id',
      p_recommendation->>'alternative_method_id',
      p_recommendation->>'reason'
    );
  end if;

  return p_uuid;
end $$;

revoke all on function public.save_analysis(uuid,text,text,text,text,text,text,
  double precision,jsonb,integer,double precision,double precision,
  double precision,double precision,integer,text,text,text,jsonb,jsonb,jsonb,jsonb)
  from public, anon;
grant execute on function public.save_analysis(uuid,text,text,text,text,text,
  text,double precision,jsonb,integer,double precision,double precision,
  double precision,double precision,integer,text,text,text,jsonb,jsonb,jsonb,jsonb)
  to authenticated;
