-- Gene - Dec, 25, 2026: add self-service account deletion RPC and exact admin dashboard summary RPC
-- Run via `supabase db push` or in the Supabase SQL Editor after 0003_security_hardening.sql.

-- 1. Self-service account deletion for App Store Guideline 5.1.1(v) and Google Play policy.
-- Client removes user-owned storage objects first, then calls delete_own_account()
-- which removes auth.users and cascades profiles, vehicles, and drives.
create or replace function public.delete_own_account()
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_uid uuid;
begin
  v_uid := (select auth.uid());
  if v_uid is null then
    raise exception 'Authentication required';
  end if;

  delete from auth.users where id = v_uid;
end;
$$;

revoke all on function public.delete_own_account() from public, anon;
grant execute on function public.delete_own_account() to authenticated;

-- 2. Exact fleet and telemetry KPI summary for the Web Admin Console (avoids 200-row client truncation).
create or replace function public.admin_dashboard_summary()
returns table (
  total_drivers bigint,
  total_vehicles bigint,
  total_cars bigint,
  total_motorcycles bigint,
  total_drives bigint,
  public_drives bigint,
  total_distance_m double precision,
  peak_speed_mps double precision
)
language plpgsql
security definer
stable
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Admin privileges required';
  end if;

  return query
  select
    (select count(*)::bigint from public.profiles),
    (select count(*)::bigint from public.vehicles where deleted_at is null),
    (select count(*)::bigint from public.vehicles where deleted_at is null and type = 'car'),
    (select count(*)::bigint from public.vehicles where deleted_at is null and type = 'motorcycle'),
    (select count(*)::bigint from public.drives where deleted_at is null),
    (select count(*)::bigint from public.drives where deleted_at is null and visibility = 'public'),
    (select coalesce(sum(distance_m), 0)::double precision from public.drives where deleted_at is null),
    (select coalesce(max(max_speed_mps), 0)::double precision from public.drives where deleted_at is null);
end;
$$;

revoke all on function public.admin_dashboard_summary() from public, anon;
grant execute on function public.admin_dashboard_summary() to authenticated;
