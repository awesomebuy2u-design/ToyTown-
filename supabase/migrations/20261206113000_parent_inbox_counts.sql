-- Before the PIN, a signed-in family sees only its own actionable totals.
-- This function takes no family or user identifier from the caller.
create function private.parent_inbox_counts()
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  caller uuid := auth.uid();
  answer jsonb;
begin
  if caller is null then
    raise insufficient_privilege;
  end if;
  with my_families as (
    select fm.family_id
    from public.family_members fm
    where fm.user_id = caller
  )
  select jsonb_build_object(
    'listings', (select count(*) from public.listings l
                 where l.family_id in (select family_id from my_families)
                   and l.status = 'pending' and l.deleted_at is null),
    'exchanges', (select count(*) from public.exchange_agreements a
                  where a.receiver_family in (select family_id from my_families)
                    and a.status = 'proposed')
  ) into answer;
  return answer;
end;
$$;

create function public.parent_inbox_counts()
returns jsonb language sql stable security invoker set search_path = '' as $$
  select private.parent_inbox_counts();
$$;

revoke all on function private.parent_inbox_counts(), public.parent_inbox_counts()
  from public, anon, authenticated;
grant execute on function private.parent_inbox_counts() to authenticated;
grant execute on function public.parent_inbox_counts() to authenticated;
notify pgrst, 'reload schema';
