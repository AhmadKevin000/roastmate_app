-- Cloud-first schema (F4 — Lampiran B).
-- Sudah dijalankan manual di Supabase SQL Editor oleh user.
-- File ini adalah jejak kanonik di repo, BUKAN untuk dijalankan ulang otomatis.
-- Catatan: search_analyses memakai versi B (string-only, tanpa cast timestamptz)
-- karena analyses.created_at bertipe text.

-- B.2.1 — Kolom anotasi
alter table public.analyses
  add column if not exists detections jsonb not null default '[]'::jsonb;

alter table public.analyses
  drop constraint if exists analyses_detections_is_array;
alter table public.analyses
  add constraint analyses_detections_is_array
  check (jsonb_typeof(detections) = 'array');

-- B.2.2 — Profil + RLS
create table if not exists public.profiles (
  user_id      uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "own profile select" on public.profiles;
create policy "own profile select" on public.profiles
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "own profile insert" on public.profiles;
create policy "own profile insert" on public.profiles
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "own profile update" on public.profiles;
create policy "own profile update" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- B.2.3 — Trigger nama otomatis + backfill
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (user_id, display_name)
  values (new.id, split_part(new.email, '@', 1))
  on conflict (user_id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- B.2.3 — Trigger nama otomatis + backfill
insert into public.profiles (user_id, display_name)
select id, split_part(email, '@', 1)
from auth.users
on conflict (user_id) do nothing;

-- B.2.4 — RPC `search_analyses`
create or replace function public.search_analyses(
  p_q       text default null,
  p_species text default null
)
returns setof public.analyses
language sql
security invoker
stable
as $$
  select * from public.analyses
  where user_id = (select auth.uid())
    and (p_species is null or species = p_species)
    and (
      p_q is null or p_q = ''
      or batch_name ilike '%' || p_q || '%'
      or species    ilike '%' || p_q || '%'
      or roast      ilike '%' || p_q || '%'
      or created_at ilike '%' || p_q || '%'
      or (
        created_at ~ '^\d{4}-\d{2}-\d{2}'
        and (
          substr(created_at, 9, 2) || ' ' ||
          (array['Jan','Feb','Mar','Apr','May','Jun',
                 'Jul','Aug','Sep','Oct','Nov','Dec'])
            [substr(created_at, 6, 2)::int] || ' ' ||
          substr(created_at, 1, 4)
        ) ilike '%' || p_q || '%'
      )
    )
  order by created_at desc
  limit 200;
$$;

grant execute on function public.search_analyses(text, text) to authenticated;

-- B.2.5 — RPC `save_analysis`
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

-- B.2.5 — RPC `save_analysis`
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
  p_recommendation  jsonb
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
    species, roast, roast_confidence, roast_distribution, visible_beans,
    defect_rate, shape_uniformity, size_uniformity, roast_uniformity,
    quality_score, quality_profile, image_path, created_at, updated_at,
    detections
  ) values (
    p_uuid, v_user, p_name, p_batch_name, p_batch_label, p_model_version,
    p_species, p_roast, p_roast_conf, p_roast_dist::text, p_visible_beans,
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
  double precision,double precision,integer,text,text,text,jsonb,jsonb,jsonb)
  from public, anon;
grant execute on function public.save_analysis(uuid,text,text,text,text,text,text,
  double precision,jsonb,integer,double precision,double precision,
  double precision,double precision,integer,text,text,text,jsonb,jsonb,jsonb)
  to authenticated;

-- B.2.6 — RPC `user_stats`
create or replace function public.user_stats()
returns jsonb
language sql
security invoker
stable
as $$
  select jsonb_build_object(
    'total_scans',   (select count(*) from public.analyses where user_id = (select auth.uid())),
    'total_recipes', (select count(*) from public.user_brew_recipes where user_id = (select auth.uid())),
    'avg_score',     (select coalesce(round(avg(quality_score)), 0) from public.analyses where user_id = (select auth.uid())),
    'species_counts', (
      select coalesce(jsonb_object_agg(species, n), '{}'::jsonb) from (
        select species, count(*) n
        from public.analyses
        where user_id = (select auth.uid())
        group by species
      ) t
    ),
    'last_scan_at',  (select max(created_at) from public.analyses where user_id = (select auth.uid()))
  );
$$;

grant execute on function public.user_stats() to authenticated;

-- B.2.7 — Index
create index if not exists idx_analyses_user_created
  on public.analyses(user_id, created_at desc);

create index if not exists idx_defects_analysis_uuid
  on public.analysis_defects(analysis_uuid);

create index if not exists idx_recs_analysis_uuid
  on public.recommendations(analysis_uuid);
