-- NIR Intelligence cloud foundation (additive; standalone NIRON is not touched).
-- Apply this migration only to the dedicated NIR Intelligence Supabase project.
-- Every row is owned by the authenticated Supabase user and protected by RLS.

create table if not exists public.nir_intelligence_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  level text not null default 'B1',
  goal text not null default '',
  role text not null default 'general',
  role_fields jsonb not null default '{}'::jsonb,
  preferences jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.nir_intelligence_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  collection text not null check (collection in (
    'chats',
    'vocabulary',
    'grammar_notes',
    'history',
    'saved_outputs',
    'dictionary_plus',
    'practice_log'
  )),
  record_key text not null,
  payload jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, collection, record_key)
);

create index if not exists nir_intelligence_records_user_collection_updated_idx
  on public.nir_intelligence_records (user_id, collection, updated_at desc);

alter table public.nir_intelligence_profiles enable row level security;
alter table public.nir_intelligence_records enable row level security;

-- Explicit authenticated-only grants; RLS remains the actual row-level boundary.
revoke all on public.nir_intelligence_profiles from anon, public;
revoke all on public.nir_intelligence_records from anon, public;
grant select, insert, update, delete on public.nir_intelligence_profiles to authenticated;
grant select, insert, update, delete on public.nir_intelligence_records to authenticated;

drop policy if exists "Users manage their own NIR Intelligence profile"
  on public.nir_intelligence_profiles;
create policy "Users manage their own NIR Intelligence profile"
  on public.nir_intelligence_profiles
  for all to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage their own NIR Intelligence records"
  on public.nir_intelligence_records;
create policy "Users manage their own NIR Intelligence records"
  on public.nir_intelligence_records
  for all to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

comment on table public.nir_intelligence_profiles is
  'NIR Intelligence-only user profile and preferences. Not shared with standalone NIRON.';
comment on table public.nir_intelligence_records is
  'NIR Intelligence-only cloud records; local storage remains available as a recovery copy.';
