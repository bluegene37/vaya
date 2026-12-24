-- Gene - Dec, 24, 2026: lock down profile inserts, cross-tenant vehicle links, private media buckets, grants, and data bounds
-- Run via `supabase db push` or in the Supabase SQL Editor after 0002_production_hardening.sql.

-- 1. Block self-service role escalation on both insert and update
create or replace function public.prevent_profile_role_escalation()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_setting('role', true) in ('postgres', 'service_role', 'supabase_admin') then
    return new;
  end if;

  if tg_op = 'INSERT' and new.role is distinct from 'driver' then
    raise exception 'Role changes require server privileges';
  end if;

  if tg_op = 'UPDATE' and new.role is distinct from old.role then
    raise exception 'Role changes require server privileges';
  end if;

  return new;
end;
$$;

drop trigger if exists profiles_prevent_role_escalation on public.profiles;
create trigger profiles_prevent_role_escalation
before insert or update on public.profiles
for each row execute function public.prevent_profile_role_escalation();

-- 2. Wrap auth.uid() in a subquery inside is_admin()
create or replace function public.is_admin()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = (select auth.uid())
      and role = 'admin'
  );
$$;

-- 3. Sanitize signup metadata lengths and retry once on concurrent username collision
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  id_suffix text;
  cleaned_username text;
  base_username text;
  fallback_display text;
begin
  id_suffix := substr(replace(new.id::text, '-', ''), 1, 8);
  cleaned_username := regexp_replace(
    coalesce(new.raw_user_meta_data ->> 'username', ''),
    '[^a-zA-Z0-9_]',
    '',
    'g'
  );

  if char_length(cleaned_username) < 3 then
    base_username := 'driver_' || id_suffix;
  else
    base_username := left(cleaned_username, 24);
  end if;

  fallback_display := left(
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Driver'
    ),
    80
  );

  begin
    insert into public.profiles (id, username, display_name)
    values (new.id, base_username, fallback_display)
    on conflict (id) do nothing;
  exception when unique_violation then
    insert into public.profiles (id, username, display_name)
    values (new.id, left(base_username, 24) || '_' || substr(id_suffix, 1, 6), fallback_display)
    on conflict (id) do nothing;
  end;

  return new;
end;
$$;

-- 4. Tighten and optimize RLS policies for profiles
drop policy if exists "Users can read own profile" on public.profiles;
create policy "Users can read own profile"
on public.profiles for select
to authenticated
using ((select auth.uid()) = id);

drop policy if exists "Users can insert own profile" on public.profiles;
create policy "Users can insert own profile"
on public.profiles for insert
to authenticated
with check ((select auth.uid()) = id and role = 'driver');

drop policy if exists "Users can update own profile" on public.profiles;
create policy "Users can update own profile"
on public.profiles for update
to authenticated
using ((select auth.uid()) = id)
with check ((select auth.uid()) = id);

-- 5. Split vehicle policies by command and require matching owner on public drive reads
drop policy if exists "Users manage own vehicles" on public.vehicles;

drop policy if exists "Users can read own vehicles" on public.vehicles;
create policy "Users can read own vehicles"
on public.vehicles for select
to authenticated
using ((select auth.uid()) = user_id);

drop policy if exists "Users can insert own vehicles" on public.vehicles;
create policy "Users can insert own vehicles"
on public.vehicles for insert
to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists "Users can update own vehicles" on public.vehicles;
create policy "Users can update own vehicles"
on public.vehicles for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

drop policy if exists "Users can delete own vehicles" on public.vehicles;
create policy "Users can delete own vehicles"
on public.vehicles for delete
to authenticated
using ((select auth.uid()) = user_id);

drop policy if exists "Vehicles on public drives readable by authenticated users" on public.vehicles;
create policy "Vehicles on public drives readable by authenticated users"
on public.vehicles for select
to authenticated
using (
  deleted_at is null
  and exists (
    select 1 from public.drives d
    where d.vehicle_id = vehicles.id
      and d.user_id = vehicles.user_id
      and d.visibility = 'public'
      and d.deleted_at is null
  )
);

-- 6. Split drive policies by command and check linked vehicle ownership
drop policy if exists "Users manage own drives" on public.drives;

drop policy if exists "Users can read own drives" on public.drives;
create policy "Users can read own drives"
on public.drives for select
to authenticated
using ((select auth.uid()) = user_id);

drop policy if exists "Users can insert own drives" on public.drives;
create policy "Users can insert own drives"
on public.drives for insert
to authenticated
with check (
  (select auth.uid()) = user_id
  and (
    vehicle_id is null
    or exists (
      select 1 from public.vehicles v
      where v.id = vehicle_id
        and v.user_id = (select auth.uid())
    )
  )
);

drop policy if exists "Users can update own drives" on public.drives;
create policy "Users can update own drives"
on public.drives for update
to authenticated
using ((select auth.uid()) = user_id)
with check (
  (select auth.uid()) = user_id
  and (
    vehicle_id is null
    or exists (
      select 1 from public.vehicles v
      where v.id = vehicle_id
        and v.user_id = (select auth.uid())
    )
  )
);

drop policy if exists "Users can delete own drives" on public.drives;
create policy "Users can delete own drives"
on public.drives for delete
to authenticated
using ((select auth.uid()) = user_id);

-- 7. Indexes for foreign key and public vehicle policy lookups
create index if not exists drives_vehicle_id_idx
  on public.drives (vehicle_id)
  where vehicle_id is not null;

create index if not exists drives_public_vehicle_owner_idx
  on public.drives (vehicle_id, user_id)
  where visibility = 'public' and deleted_at is null;

-- 8. Trim default grants to least privilege
revoke all on table public.profiles, public.vehicles, public.drives from anon;
revoke truncate, references, trigger on table public.profiles, public.vehicles, public.drives from authenticated;
revoke delete on table public.profiles from authenticated;

revoke all on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.prevent_profile_role_escalation() from public, anon, authenticated;
revoke all on function public.set_updated_at() from public, anon, authenticated;

-- 9. Switch media buckets to private and scope storage.objects policies to authenticated users
update storage.buckets
  set public = false
  where id in ('vehicle-photos', 'drive-photos');

drop policy if exists "Public read access for Vaya media" on storage.objects;

drop policy if exists "Users read own Vaya media" on storage.objects;
create policy "Users read own Vaya media"
on storage.objects for select
to authenticated
using (
  bucket_id in ('vehicle-photos', 'drive-photos')
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "Admins read all Vaya media" on storage.objects;
create policy "Admins read all Vaya media"
on storage.objects for select
to authenticated
using (
  bucket_id in ('vehicle-photos', 'drive-photos')
  and public.is_admin()
);

drop policy if exists "Authenticated users read public drive media" on storage.objects;
create policy "Authenticated users read public drive media"
on storage.objects for select
to authenticated
using (
  bucket_id = 'drive-photos'
  and exists (
    select 1 from public.drives d
    where d.user_id::text = (storage.foldername(name))[1]
      and d.id::text = (storage.foldername(name))[2]
      and d.visibility = 'public'
      and d.deleted_at is null
  )
);

drop policy if exists "Authenticated users read public vehicle media" on storage.objects;
create policy "Authenticated users read public vehicle media"
on storage.objects for select
to authenticated
using (
  bucket_id = 'vehicle-photos'
  and exists (
    select 1
    from public.vehicles v
    join public.drives d
      on d.vehicle_id = v.id
     and d.user_id = v.user_id
    where v.user_id::text = (storage.foldername(name))[1]
      and (
        starts_with(name, v.user_id::text || '/' || v.id::text || '_')
        or starts_with(name, v.user_id::text || '/' || v.id::text || '.')
      )
      and v.deleted_at is null
      and d.visibility = 'public'
      and d.deleted_at is null
  )
);

drop policy if exists "Users upload to own folder in Vaya media" on storage.objects;
create policy "Users upload to own folder in Vaya media"
on storage.objects for insert
to authenticated
with check (
  bucket_id in ('vehicle-photos', 'drive-photos')
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and position('..' in name) = 0
);

drop policy if exists "Users update own files in Vaya media" on storage.objects;
create policy "Users update own files in Vaya media"
on storage.objects for update
to authenticated
using (
  bucket_id in ('vehicle-photos', 'drive-photos')
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and position('..' in name) = 0
)
with check (
  bucket_id in ('vehicle-photos', 'drive-photos')
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and position('..' in name) = 0
);

drop policy if exists "Users delete own files in Vaya media" on storage.objects;
create policy "Users delete own files in Vaya media"
on storage.objects for delete
to authenticated
using (
  bucket_id in ('vehicle-photos', 'drive-photos')
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and position('..' in name) = 0
);

-- 10. Data length, range, and JSON array bounds checks
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'profiles_username_len_chk') then
    alter table public.profiles
      add constraint profiles_username_len_chk
      check (char_length(username) between 2 and 40);
  end if;

  if not exists (select 1 from pg_constraint where conname = 'profiles_display_name_len_chk') then
    alter table public.profiles
      add constraint profiles_display_name_len_chk
      check (char_length(display_name) between 1 and 80);
  end if;

  if not exists (select 1 from pg_constraint where conname = 'profiles_bio_len_chk') then
    alter table public.profiles
      add constraint profiles_bio_len_chk
      check (bio is null or char_length(bio) <= 500);
  end if;

  if not exists (select 1 from pg_constraint where conname = 'profiles_avatar_url_chk') then
    alter table public.profiles
      add constraint profiles_avatar_url_chk
      check (
        avatar_url is null
        or (
          char_length(avatar_url) <= 512
          and position('..' in avatar_url) = 0
          and (avatar_url ~* '^https://' or avatar_url !~ '://')
        )
      );
  end if;

  if not exists (select 1 from pg_constraint where conname = 'vehicles_text_len_chk') then
    alter table public.vehicles
      add constraint vehicles_text_len_chk
      check (
        char_length(nickname) <= 80
        and char_length(make) between 1 and 80
        and char_length(model) between 1 and 80
        and (trim is null or char_length(trim) <= 80)
        and (engine_spec is null or char_length(engine_spec) <= 120)
      );
  end if;

  if not exists (select 1 from pg_constraint where conname = 'vehicles_bounds_chk') then
    alter table public.vehicles
      add constraint vehicles_bounds_chk
      check (
        (year is null or year between 1885 and 2100)
        and (horsepower is null or horsepower between 0 and 10000)
        and color_hex ~ '^#[0-9A-Fa-f]{6}$'
      );
  end if;

  if not exists (select 1 from pg_constraint where conname = 'vehicles_mods_chk') then
    alter table public.vehicles
      add constraint vehicles_mods_chk
      check (jsonb_typeof(mods) = 'array' and jsonb_array_length(mods) <= 50);
  end if;

  if not exists (select 1 from pg_constraint where conname = 'vehicles_photo_url_chk') then
    alter table public.vehicles
      add constraint vehicles_photo_url_chk
      check (
        photo_url is null
        or (
          char_length(photo_url) <= 512
          and position('..' in photo_url) = 0
          and (photo_url ~* '^https://' or photo_url !~ '://')
        )
      );
  end if;

  if not exists (select 1 from pg_constraint where conname = 'drives_text_len_chk') then
    alter table public.drives
      add constraint drives_text_len_chk
      check (
        char_length(title) between 1 and 120
        and (notes is null or char_length(notes) <= 2000)
        and (encoded_polyline is null or char_length(encoded_polyline) <= 500000)
      );
  end if;

  if not exists (select 1 from pg_constraint where conname = 'drives_metrics_bounds_chk') then
    alter table public.drives
      add constraint drives_metrics_bounds_chk
      check (
        distance_m >= 0
        and duration_sec >= 0
        and moving_duration_sec >= 0
        and max_speed_mps >= 0
        and avg_speed_mps >= 0
        and elevation_gain_m >= 0
        and (start_lat is null or start_lat between -90 and 90)
        and (start_lng is null or start_lng between -180 and 180)
        and (end_lat is null or end_lat between -90 and 90)
        and (end_lng is null or end_lng between -180 and 180)
      );
  end if;

  if not exists (select 1 from pg_constraint where conname = 'drives_json_bounds_chk') then
    alter table public.drives
      add constraint drives_json_bounds_chk
      check (
        jsonb_typeof(telemetry_samples) = 'array'
        and jsonb_array_length(telemetry_samples) <= 2000
        and jsonb_typeof(photo_urls) = 'array'
        and jsonb_array_length(photo_urls) <= 20
      );
  end if;
end;
$$;
