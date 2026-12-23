-- Gene - Dec, 23, 2026: tighten RLS, add admin role, and cap storage uploads
-- Run via `supabase db push` or in the Supabase SQL Editor after 0001_initial_schema.sql.

-- 1. Role column on profiles (driver by default, promote admins from SQL Editor)
alter table public.profiles
  add column if not exists role text not null default 'driver'
  check (role in ('driver', 'admin'));

-- 2. Lock search_path on set_updated_at
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

-- 3. Block self-service role escalation from client JWTs
create or replace function public.prevent_profile_role_escalation()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.role is distinct from old.role
     and current_setting('role', true) not in ('postgres', 'service_role', 'supabase_admin') then
    raise exception 'Role changes require server privileges';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_prevent_role_escalation on public.profiles;
create trigger profiles_prevent_role_escalation
before update on public.profiles
for each row execute function public.prevent_profile_role_escalation();

-- 4. Helper used by admin read policies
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
    where id = auth.uid()
      and role = 'admin'
  );
$$;

-- 5. Avoid unique username collision when two users pick the same handle at signup
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  base_username text;
  fallback_username text;
  fallback_display text;
begin
  base_username := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'username'), ''),
    'driver_' || substr(replace(new.id::text, '-', ''), 1, 8)
  );
  fallback_username := base_username;
  if exists (select 1 from public.profiles where username = fallback_username) then
    fallback_username := base_username || '_' || substr(replace(new.id::text, '-', ''), 1, 6);
  end if;

  fallback_display := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
    split_part(coalesce(new.email, 'Driver'), '@', 1)
  );

  insert into public.profiles (id, username, display_name)
  values (new.id, fallback_username, fallback_display)
  on conflict (id) do nothing;

  return new;
end;
$$;

-- 6. Replace broad profile read policy with scoped owner, public-drive, and admin access
drop policy if exists "Profiles readable by authenticated users" on public.profiles;
drop policy if exists "Users can read own profile" on public.profiles;
create policy "Users can read own profile"
on public.profiles for select
to authenticated
using (auth.uid() = id);

drop policy if exists "Profiles on public drives readable by authenticated users" on public.profiles;
create policy "Profiles on public drives readable by authenticated users"
on public.profiles for select
to authenticated
using (
  exists (
    select 1 from public.drives d
    where d.user_id = profiles.id
      and d.visibility = 'public'
      and d.deleted_at is null
  )
);

drop policy if exists "Admins can read all profiles" on public.profiles;
create policy "Admins can read all profiles"
on public.profiles for select
to authenticated
using (public.is_admin());

drop policy if exists "Admins can read all vehicles" on public.vehicles;
create policy "Admins can read all vehicles"
on public.vehicles for select
to authenticated
using (public.is_admin());

drop policy if exists "Admins can read all drives" on public.drives;
create policy "Admins can read all drives"
on public.drives for select
to authenticated
using (public.is_admin());

-- 7. Keep at most one active primary vehicle per user
create unique index if not exists vehicles_one_primary_per_user_idx
  on public.vehicles (user_id)
  where is_primary = true and deleted_at is null;

-- 8. Limit photo buckets to 10 MB image uploads
update storage.buckets
  set file_size_limit = 10485760,
      allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif']
  where id in ('vehicle-photos', 'drive-photos');
