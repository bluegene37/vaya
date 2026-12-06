-- Vaya initial schema, RLS policies, triggers, and media storage buckets.
-- Run via `supabase db push` or in the Supabase SQL Editor.

create extension if not exists "pgcrypto";

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

-- 1. Driver profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null,
  display_name text not null,
  avatar_url text,
  bio text,
  preferred_unit text not null default 'metric' check (preferred_unit in ('metric', 'imperial')),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now())
);

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

alter table public.profiles enable row level security;

create policy "Profiles readable by authenticated users"
on public.profiles for select
to authenticated
using (true);

create policy "Users can insert own profile"
on public.profiles for insert
to authenticated
with check (auth.uid() = id);

create policy "Users can update own profile"
on public.profiles for update
to authenticated
using (auth.uid() = id)
with check (auth.uid() = id);

-- Auto-create profile when a user signs up.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  fallback_username text;
  fallback_display text;
begin
  fallback_username := coalesce(
    nullif(new.raw_user_meta_data ->> 'username', ''),
    'driver_' || substr(replace(new.id::text, '-', ''), 1, 8)
  );
  fallback_display := coalesce(
    nullif(new.raw_user_meta_data ->> 'display_name', ''),
    split_part(coalesce(new.email, 'Driver'), '@', 1)
  );

  insert into public.profiles (id, username, display_name)
  values (new.id, fallback_username, fallback_display)
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

-- 2. Garage vehicles (cars & motorcycles)
create table if not exists public.vehicles (
  id uuid primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in ('car', 'motorcycle')),
  nickname text not null default '',
  make text not null,
  model text not null,
  year int,
  trim text,
  color_hex text not null default '#FF4D1A',
  engine_spec text,
  horsepower int,
  mods jsonb not null default '[]'::jsonb,
  photo_url text,
  is_primary boolean not null default false,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz
);

create index if not exists vehicles_user_updated_idx
  on public.vehicles (user_id, updated_at desc);

create trigger vehicles_set_updated_at
before update on public.vehicles
for each row execute function public.set_updated_at();

alter table public.vehicles enable row level security;

create policy "Users manage own vehicles"
on public.vehicles for all
to authenticated
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- 3. Recorded drives & telemetry summaries
create table if not exists public.drives (
  id uuid primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  vehicle_id uuid references public.vehicles(id) on delete set null,
  title text not null,
  notes text,
  mode text not null default 'road_cruise' check (mode in ('road_cruise', 'scenic_tour', 'twisties', 'track_day')),
  visibility text not null default 'private' check (visibility in ('private', 'unlisted', 'public')),
  started_at timestamptz not null,
  ended_at timestamptz,
  distance_m double precision not null default 0,
  duration_sec int not null default 0,
  moving_duration_sec int not null default 0,
  max_speed_mps double precision not null default 0,
  avg_speed_mps double precision not null default 0,
  elevation_gain_m double precision not null default 0,
  max_altitude_m double precision not null default 0,
  start_lat double precision,
  start_lng double precision,
  end_lat double precision,
  end_lng double precision,
  encoded_polyline text,
  telemetry_samples jsonb not null default '[]'::jsonb,
  photo_urls jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  deleted_at timestamptz
);

create index if not exists drives_user_started_idx
  on public.drives (user_id, started_at desc);

create index if not exists drives_user_updated_idx
  on public.drives (user_id, updated_at desc);

create index if not exists drives_public_feed_idx
  on public.drives (visibility, started_at desc)
  where deleted_at is null;

create trigger drives_set_updated_at
before update on public.drives
for each row execute function public.set_updated_at();

alter table public.drives enable row level security;

create policy "Users manage own drives"
on public.drives for all
to authenticated
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

-- Phase 2 ready: allow authenticated read of public non-deleted drives and linked vehicles.
create policy "Public drives readable by authenticated users"
on public.drives for select
to authenticated
using (visibility = 'public' and deleted_at is null);

create policy "Vehicles on public drives readable by authenticated users"
on public.vehicles for select
to authenticated
using (
  deleted_at is null
  and exists (
    select 1 from public.drives d
    where d.vehicle_id = vehicles.id
      and d.visibility = 'public'
      and d.deleted_at is null
  )
);

-- 4. Storage buckets for vehicle and drive photos
insert into storage.buckets (id, name, public)
values
  ('vehicle-photos', 'vehicle-photos', true),
  ('drive-photos', 'drive-photos', true)
on conflict (id) do nothing;

create policy "Public read access for Vaya media"
on storage.objects for select
using (bucket_id in ('vehicle-photos', 'drive-photos'));

create policy "Users upload to own folder in Vaya media"
on storage.objects for insert
to authenticated
with check (
  bucket_id in ('vehicle-photos', 'drive-photos')
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Users update own files in Vaya media"
on storage.objects for update
to authenticated
using (
  bucket_id in ('vehicle-photos', 'drive-photos')
  and (storage.foldername(name))[1] = auth.uid()::text
);

create policy "Users delete own files in Vaya media"
on storage.objects for delete
to authenticated
using (
  bucket_id in ('vehicle-photos', 'drive-photos')
  and (storage.foldername(name))[1] = auth.uid()::text
);
