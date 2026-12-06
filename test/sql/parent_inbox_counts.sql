begin;
do $$
declare
  first_adult uuid;
  first_family uuid;
  second_adult uuid;
  second_family uuid;
  toy uuid;
  live_toy uuid;
  conversation uuid;
  inbound uuid;
  target jsonb;
begin
  if current_setting('toytown.isolated_test_database',true) is distinct from 'on' then
    raise exception 'Isolated fixture required';
  end if;
  select user_id,family_id into strict first_adult,first_family
    from public.family_members order by family_id limit 1;
  select user_id,family_id into strict second_adult,second_family
    from public.family_members where family_id<>first_family limit 1;
  insert into public.listings(family_id,title,condition,deal_type,city,status)
    values(first_family,'Waiting for parent','used','exchange','Полтава','pending') returning id into toy;
  insert into public.listings(family_id,title,condition,deal_type,city,status)
    values(first_family,'Exchanging','used','exchange','Полтава','approved') returning id into live_toy;
  insert into public.family_conversations(family_a,family_b,listing_id)
    values(least(first_family,second_family),greatest(first_family,second_family),live_toy)
    returning id into conversation;
  insert into public.exchange_agreements(conversation_id,listing_id,proposer_family,receiver_family,created_by,note)
    values(conversation,live_toy,second_family,first_family,second_adult,'Private note')
    returning id into inbound;

  perform set_config('request.headers','{}',true);
  perform set_config('request.jwt.claim.sub',first_adult::text,true);
  target := public.parent_inbox_counts();
  execute 'set local role authenticated';
  if public.parent_inbox_counts() is distinct from target
     or (target->>'listings')::integer < 1 or (target->>'exchanges')::integer < 1
     or target - 'listings' - 'exchanges' <> '{}'::jsonb then
    raise exception 'PIN-free result did not contain only the expected counts';
  end if;
  if exists (select 1 from public.exchange_agreements where id=inbound) then
    raise exception 'Aggregate RPC unlocked the underlying exchange';
  end if;
  execute 'reset role';

  perform set_config('request.jwt.claim.sub',second_adult::text,true);
  execute 'set local role authenticated';
  declare outgoing_counts jsonb := public.parent_inbox_counts();
  begin
    execute 'reset role';
    update public.exchange_agreements set status='rejected' where id=inbound;
    update public.listings set status='rejected' where id=toy;
    execute 'set local role authenticated';
    if public.parent_inbox_counts() is distinct from outgoing_counts then
      raise exception 'Other family saw pending listing or outgoing exchange';
    end if;
  end;

  perform set_config('request.jwt.claim.sub',first_adult::text,true);
  if public.parent_inbox_counts() is distinct from jsonb_build_object(
      'listings',(target->>'listings')::int-1, 'exchanges',(target->>'exchanges')::int-1) then
    raise exception 'Resolved items remain counted';
  end if;
  execute 'reset role';

  perform set_config('request.jwt.claim.sub','',true);
  execute 'set local role anon';
  begin
    perform public.parent_inbox_counts();
    raise exception 'Anonymous caller read parent counts';
  exception when insufficient_privilege then null;
  end;
  execute 'reset role';
end;
$$;
rollback;
select 'Parent inbox: count-only, household-scoped, PIN-free; changes and anonymous denial verified' as result;
