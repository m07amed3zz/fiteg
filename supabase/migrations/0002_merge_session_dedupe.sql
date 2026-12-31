-- Fix: the first merge_session unioned the sets but kept duplicates when both
-- sides carried the same set id. This version keeps one entry per set id
-- (the incoming copy wins when it is the newer document) and sorts by setIndex.

create or replace function public.merge_session(p_id text, p_data jsonb, p_updated timestamptz)
returns public.docs
language plpgsql
security invoker
as $$
declare
  existing public.docs;
  merged jsonb;
  incoming_newer boolean;
begin
  select * into existing from public.docs
   where user_id = auth.uid() and entity = 'session' and id = p_id;

  if existing.id is null then
    insert into public.docs (entity, id, data, updated_at)
    values ('session', p_id, p_data, p_updated)
    returning * into existing;
    return existing;
  end if;

  incoming_newer := p_updated > existing.updated_at;

  with all_sets as (
    select value as s, 0 as prio from jsonb_array_elements(coalesce(existing.data -> 'sets', '[]'::jsonb))
    union all
    select value as s, 1 as prio from jsonb_array_elements(coalesce(p_data -> 'sets', '[]'::jsonb))
  ),
  ranked as (
    select distinct on (s ->> 'id') s
      from all_sets
     order by (s ->> 'id'), (case when incoming_newer then prio else -prio end) desc
  )
  select jsonb_agg(s order by coalesce((s ->> 'setIndex')::int, 0)) into merged from ranked;

  merged := jsonb_set(
    case when incoming_newer then p_data else existing.data end,
    '{sets}',
    coalesce(merged, '[]'::jsonb)
  );

  update public.docs
     set data = merged,
         updated_at = greatest(existing.updated_at, p_updated)
   where user_id = auth.uid() and entity = 'session' and id = p_id
   returning * into existing;

  return existing;
end;
$$;
