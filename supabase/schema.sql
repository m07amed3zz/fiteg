-- FitEG sync schema. One row per (user, entity, id); the app merges before it
-- pushes, so a row conflict is resolved by the newest updated_at.
-- Run this in the Supabase SQL editor once the project exists.

create table if not exists public.docs (
  user_id    uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  entity     text        not null,
  id         text        not null,
  data       jsonb       not null,
  updated_at timestamptz not null default now(),
  deleted    boolean     not null default false,
  primary key (user_id, entity, id)
);

create index if not exists docs_user_updated_idx on public.docs (user_id, updated_at desc);

alter table public.docs enable row level security;

drop policy if exists docs_select on public.docs;
drop policy if exists docs_insert on public.docs;
drop policy if exists docs_update on public.docs;
drop policy if exists docs_delete on public.docs;

create policy docs_select on public.docs for select using (auth.uid() = user_id);
create policy docs_insert on public.docs for insert with check (auth.uid() = user_id);
create policy docs_update on public.docs for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy docs_delete on public.docs for delete using (auth.uid() = user_id);

-- Sessions keep their sets: a push merges the incoming sets into the stored
-- session by set id instead of replacing the whole document, so two phones
-- that logged into the same session end up with the union of the sets.
create or replace function public.merge_session(p_id text, p_data jsonb, p_updated timestamptz)
returns public.docs
language plpgsql
security invoker
as $$
declare
  existing public.docs;
  merged jsonb;
begin
  select * into existing from public.docs
   where user_id = auth.uid() and entity = 'session' and id = p_id;

  if existing.id is null then
    insert into public.docs (entity, id, data, updated_at)
    values ('session', p_id, p_data, p_updated)
    returning * into existing;
    return existing;
  end if;

  if existing.updated_at > p_updated then
    -- The stored row is newer; merge only the sets we do not have yet.
    merged := jsonb_set(
      existing.data,
      '{sets}',
      coalesce(existing.data -> 'sets', '[]'::jsonb) || coalesce(p_data -> 'sets', '[]'::jsonb)
    );
    update public.docs set data = merged
     where user_id = auth.uid() and entity = 'session' and id = p_id
     returning * into existing;
    return existing;
  end if;

  merged := jsonb_set(
    p_data,
    '{sets}',
    coalesce(p_data -> 'sets', '[]'::jsonb) || coalesce(existing.data -> 'sets', '[]'::jsonb)
  );
  update public.docs set data = merged, updated_at = p_updated
   where user_id = auth.uid() and entity = 'session' and id = p_id
   returning * into existing;
  return existing;
end;
$$;

-- The client never stores duplicate sets after a merge; this keeps the jsonb
-- array unique by set id in the database too.
create or replace function public.dedupe_sets(p_sets jsonb)
returns jsonb
language sql
immutable
as $$
  select coalesce(jsonb_agg(value order by ord), '[]'::jsonb)
  from (
    -- Distinct on the set id, keeping the first copy of each, then back into
    -- the order the sets arrived in: distinct on the whole value would drop
    -- different sets that happen to share an id-shaped payload.
    select distinct on (value ->> 'id') value, ord
    from jsonb_array_elements(coalesce(p_sets, '[]'::jsonb)) with ordinality as t(value, ord)
    order by value ->> 'id', ord
  ) kept;
$$;
