-- Run this once in Supabase Dashboard > SQL Editor > New query.
-- Create sajju_admin from the Supabase Dashboard's Auth > Users page, then
-- run the two bootstrap INSERT statements at the bottom of this file.

create table if not exists public.players (
  user_id uuid primary key references auth.users(id) on delete cascade,
  username text not null check (username ~ '^[a-z0-9_]{3,16}$'),
  profile jsonb not null default '{"v":2,"stamp":0,"cash":1000,"earned":0,"owned":[0],"car":0,"paint":0,"bests":{},"laps":{}}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists players_username_lower_unique
  on public.players (lower(username));

alter table public.players enable row level security;
grant select, insert, update on public.players to authenticated;

drop policy if exists players_read_self on public.players;
create policy players_read_self on public.players
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists players_create_self on public.players;
create policy players_create_self on public.players
  for insert to authenticated with check ((select auth.uid()) = user_id);

drop policy if exists players_update_self on public.players;
create policy players_update_self on public.players
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create table if not exists public.game_admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.game_admins enable row level security;
revoke all on public.game_admins from anon, authenticated;

create or replace function public.is_game_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.game_admins where user_id = (select auth.uid())
  );
$$;
revoke all on function public.is_game_admin() from public, anon;
grant execute on function public.is_game_admin() to authenticated;

create or replace function public.admin_adjust_money(
  p_username text,
  p_amount bigint,
  p_mode text
)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_admin public.players%rowtype;
  v_target public.players%rowtype;
  v_admin_cash bigint;
  v_target_cash bigint;
  v_target_earned bigint;
begin
  if not exists (select 1 from public.game_admins where user_id = (select auth.uid())) then
    raise exception 'Administrator access required';
  end if;
  if p_amount is null or p_amount < 1 or p_amount > 1000000000 then
    raise exception 'Amount must be from 1 to 1000000000';
  end if;
  if p_mode not in ('grant', 'gift') then raise exception 'Invalid money action'; end if;

  select * into v_admin from public.players where user_id = (select auth.uid()) for update;
  if not found then raise exception 'Administrator profile not found'; end if;
  select * into v_target from public.players where lower(username) = lower(p_username) for update;
  if not found then raise exception 'Target account not found'; end if;
  if p_mode = 'gift' and v_target.user_id = v_admin.user_id then
    raise exception 'Choose a different account for a gift';
  end if;

  v_admin_cash := coalesce((v_admin.profile->>'cash')::bigint, 0);
  v_target_cash := coalesce((v_target.profile->>'cash')::bigint, 0);
  v_target_earned := coalesce((v_target.profile->>'earned')::bigint, 0);
  if v_target_cash > 9007199254740991 - p_amount then raise exception 'Target balance is too large'; end if;
  if p_mode = 'gift' and v_admin_cash < p_amount then raise exception 'Administrator balance is too low'; end if;

  update public.players
    set profile = jsonb_set(
      jsonb_set(profile, '{cash}', to_jsonb(v_target_cash + p_amount), true),
      '{earned}', to_jsonb(v_target_earned + p_amount), true
    ), updated_at = now()
    where user_id = v_target.user_id;

  if p_mode = 'gift' then
    update public.players
      set profile = jsonb_set(profile, '{cash}', to_jsonb(v_admin_cash - p_amount), true),
          updated_at = now()
      where user_id = v_admin.user_id;
  end if;
end;
$$;
revoke all on function public.admin_adjust_money(text, bigint, text) from public, anon;
grant execute on function public.admin_adjust_money(text, bigint, text) to authenticated;

create or replace function public.admin_gift_car(p_username text, p_car_index integer)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_target public.players%rowtype;
  v_owned jsonb;
begin
  if not exists (select 1 from public.game_admins where user_id = (select auth.uid())) then
    raise exception 'Administrator access required';
  end if;
  if p_car_index is null or p_car_index < 0 or p_car_index > 9 then
    raise exception 'Invalid car selection';
  end if;
  select * into v_target from public.players where lower(username) = lower(p_username) for update;
  if not found then raise exception 'Target account not found'; end if;
  if v_target.user_id = (select auth.uid()) then raise exception 'Choose another account'; end if;

  v_owned := coalesce(v_target.profile->'owned', '[]'::jsonb);
  if not exists (
    select 1 from jsonb_array_elements_text(v_owned) as c(value)
    where c.value::integer = p_car_index
  ) then
    v_owned := v_owned || to_jsonb(p_car_index);
  end if;
  update public.players
    set profile = jsonb_set(profile, '{owned}', v_owned, true), updated_at = now()
    where user_id = v_target.user_id;
end;
$$;
revoke all on function public.admin_gift_car(text, integer) from public, anon;
grant execute on function public.admin_gift_car(text, integer) to authenticated;

-- After creating the Auth user sajju_admin@duskdrift.game in the Dashboard,
-- run these once to create its game profile and grant admin access:
insert into public.players (user_id, username)
select id, 'sajju_admin' from auth.users where email = 'sajju_admin@duskdrift.game'
on conflict (user_id) do nothing;

insert into public.game_admins (user_id)
select id from auth.users where email = 'sajju_admin@duskdrift.game'
on conflict do nothing;
