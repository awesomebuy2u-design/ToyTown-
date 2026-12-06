begin;
do $$
<<web_tests>>
declare
  owner_id uuid;
  other_owner uuid;
  family uuid;
  other_family uuid;
  owner_session uuid := gen_random_uuid();
  toy uuid;
  hidden_toy uuid;
  pending_toy uuid;
  new_toy uuid;
  exchange_toy uuid;
  foreign_toy uuid;
  conversation uuid;
  agreement uuid;
  projection jsonb;
begin
  if current_setting('toytown.isolated_test_database',true) is distinct from 'on' then
    raise exception 'Isolated fixture required';
  end if;
  select user_id,family_id into owner_id,family from public.family_members order by family_id limit 1;
  select user_id,family_id into other_owner,other_family from public.family_members where family_id<>family limit 1;
  insert into auth.sessions(id,user_id) values(owner_session,owner_id);
  insert into private.guardian_sessions(session_id,user_id,token_digest,active_until,expires_at)
    values(owner_session,owner_id,extensions.digest('isolated token','sha256'),
      statement_timestamp()+interval '20 minutes', statement_timestamp()+interval '1 hour');
  insert into public.listings(family_id,title,description,condition,deal_type,city,price,photo_path,status)
    values(family,'Original listing text','Private fixture contact', 'used','sale','Полтава',250,'fixture/private.png','approved')
    returning id into toy;
  insert into public.listings(family_id,title,condition,deal_type,city,price,status)
    values(family,'Not opted in','used','sale','Полтава',200,'approved') returning id into hidden_toy;
  insert into public.listings(family_id,title,condition,deal_type,city,price,status)
    values(family,'Pending', 'used','sale','Полтава',200,'pending') returning id into pending_toy;
  insert into public.listings(family_id,title,condition,deal_type,city,price,status)
    values(family,'New', 'new','sale','Полтава',200,'approved') returning id into new_toy;
  insert into public.listings(family_id,title,condition,deal_type,city,price,status)
    values(family,'Exchange', 'used','exchange','Полтава',200,'approved') returning id into exchange_toy;
  insert into public.listings(family_id,title,condition,deal_type,city,price,status)
    values(other_family,'Not ours', 'used','sale','Полтава',200,'approved') returning id into foreign_toy;

  execute 'set local role anon';
  if exists(select 1 from public.search_engine_toys()) then
    raise exception 'Existing approved listings must not opt in automatically';
  end if;
  begin perform count(*) from public.listings; raise exception 'Anon retained full listing access';
    exception when insufficient_privilege then null; end;
  begin perform count(*) from public.public_listings; raise exception 'Anon retained legacy view access';
    exception when insufficient_privilege then null; end;
  begin perform public.set_listing_search_visibility(toy,'Toy'); raise exception 'Anon wrote a title';
    exception when insufficient_privilege then null; end;
  execute 'reset role';

  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',owner_session)::text,true);
  perform set_config('request.headers','{}',true);
  execute 'set local role authenticated';
  begin perform public.set_listing_search_visibility(toy,'Toy'); raise exception 'Child published the listing to web search';
    exception when insufficient_privilege then null; end;
  begin perform public.listing_search_public_title(toy); raise exception 'Child opened the publishing controls';
    exception when insufficient_privilege then null; end;
  perform set_config('request.headers','{"x-toytown-guardian":"isolated token"}',true);
  begin perform public.set_listing_search_visibility(foreign_toy,'Toy'); raise exception 'Foreign listing was published';
    exception when insufficient_privilege then null; end;
  begin perform public.listing_search_public_title(foreign_toy); raise exception 'Foreign title was visible';
    exception when insufficient_privilege then null; end;
  begin perform public.set_listing_search_visibility(pending_toy,'Toy'); raise exception 'Pending listing was published';
    exception when invalid_parameter_value then null; end;
  begin perform public.set_listing_search_visibility(new_toy,'Toy'); raise exception 'New toy was published as used';
    exception when invalid_parameter_value then null; end;
  begin perform public.set_listing_search_visibility(exchange_toy,'Toy'); raise exception 'Non-sale toy was published';
    exception when invalid_parameter_value then null; end;
  begin perform public.set_listing_search_visibility(toy,'Машинка +380 50 123 45 67'); raise exception 'Phone number accepted';
    exception when invalid_parameter_value then null; end;
  begin perform public.set_listing_search_visibility(toy,'Машинка example.ua'); raise exception 'Link accepted';
    exception when invalid_parameter_value then null; end;
  begin
    insert into private.listing_search_visibility values(toy,'Bypass');
    raise exception 'Direct write bypassed the protected method';
  exception when insufficient_privilege then null; end;
  if not exists(select 1 from public.public_listings where id=toy) then
    raise exception 'Signed-in catalogue lost access';
  end if;
  perform public.set_listing_search_visibility(toy,'  Дерев’яний потяг LEGO 60312  ');
  if public.listing_search_public_title(toy) is distinct from 'Дерев’яний потяг LEGO 60312' then
    raise exception 'PIN-protected title was not saved';
  end if;
  execute 'reset role';
  perform set_config('request.jwt.claim.sub','',true);
  perform set_config('request.jwt.claims','{}',true);
  perform set_config('request.headers','{}',true);

  execute 'set local role anon';
  select to_jsonb(s) into projection from public.search_engine_toy(toy) s;
  if projection is distinct from jsonb_build_object(
    'id',toy,'title','Дерев’яний потяг LEGO 60312','price',250,'condition','used'
  ) then
    raise exception 'Incorrect fields or data leak in projection: %', projection;
  end if;
  if (select count(*) from public.search_engine_toys()) <> 1
     or exists(select 1 from public.search_engine_toy(hidden_toy)) then
    raise exception 'A non-opted-in listing was exposed';
  end if;
  execute 'reset role';

  insert into public.family_conversations(family_a,family_b,listing_id)
    values(least(family,other_family),greatest(family,other_family),toy) returning id into conversation;
  insert into public.exchange_agreements(conversation_id,listing_id,proposer_family,receiver_family,created_by,note)
    values(conversation,toy,other_family,family,other_owner,'Fixture negotiation') returning id into agreement;
  update public.exchange_agreements set status='accepted' where id=agreement;
  if exists(select 1 from public.search_engine_toy(toy)) then
    raise exception 'Reserved toy was advertised as available';
  end if;
  update public.exchange_agreements set status='cancelled' where id=agreement;
  update public.listings set price=300 where id=toy;
  if (select price from public.search_engine_toy(toy)) is distinct from 300::numeric then
    raise exception 'Public projection did not reflect current price after reservation release';
  end if;
  perform set_config('request.jwt.claim.sub',owner_id::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',owner_session)::text,true);
  perform set_config('request.headers','{"x-toytown-guardian":"isolated token"}',true);
  execute 'set local role authenticated';
  perform public.set_listing_search_visibility(toy,null);
  if exists(select 1 from public.search_engine_toy(toy)) then raise exception 'Opt-out did not hide toy'; end if;
  perform public.set_listing_search_visibility(toy,'Дерев’яний потяг');
  execute 'reset role';
  update public.listings set status='archived' where id=toy;
  update public.listings set status='approved' where id=toy;
  if exists(select 1 from public.search_engine_toy(toy)) then
    raise exception 'Previously archived listing reappeared without fresh consent';
  end if;
  execute 'set local role authenticated';
  perform public.set_listing_search_visibility(toy,'Дерев’яний потяг');
  perform public.delete_own_listing(toy);
  execute 'reset role';
  if exists(select 1 from public.search_engine_toy(toy))
     or exists(select 1 from private.listing_search_visibility where listing_id=toy) then
    raise exception 'Deleted listing remained public or retained its opt-in';
  end if;
end;
$$;
select 'public web discovery tests passed' as result;
rollback;
