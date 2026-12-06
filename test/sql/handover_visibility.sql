begin;
do $$
declare
  seller uuid;
  seller_family uuid;
  buyer uuid;
  buyer_family uuid;
  seller_session uuid := gen_random_uuid();
  buyer_session uuid := gen_random_uuid();
  kind text;
  toy uuid;
  conversation uuid;
  agreement uuid;
begin
  if current_setting('toytown.isolated_test_database',true) is distinct from 'on' then
    raise exception 'Isolated fixture required';
  end if;
  select user_id,family_id into strict seller,seller_family
    from public.family_members order by family_id limit 1;
  select user_id,family_id into strict buyer,buyer_family
    from public.family_members where family_id <> seller_family limit 1;
  insert into auth.sessions(id,user_id) values (seller_session,seller),(buyer_session,buyer);
  insert into private.guardian_sessions(session_id,user_id,token_digest,active_until,expires_at)
  values
    (seller_session,seller,extensions.digest('seller fixture token','sha256'),now()+interval '20 minutes',now()+interval '1 hour'),
    (buyer_session,buyer,extensions.digest('buyer fixture token','sha256'),now()+interval '20 minutes',now()+interval '1 hour');

  foreach kind in array array['sale','exchange'] loop
    insert into public.listings(family_id,title,condition,deal_type,city,price,status)
      values(seller_family,'Fixture toy','used',kind,'Полтава',case when kind='sale' then 250 end,'approved')
      returning id into toy;
    insert into public.family_conversations(family_a,family_b,listing_id)
      values(least(seller_family,buyer_family),greatest(seller_family,buyer_family),toy)
      returning id into conversation;

    if kind='sale' then
      perform set_config('request.jwt.claim.sub',seller::text,true);
      perform set_config('request.jwt.claims',jsonb_build_object('session_id',seller_session)::text,true);
      perform set_config('request.headers','{"x-toytown-guardian":"seller fixture token"}',true);
      execute 'set local role authenticated';
      perform public.set_listing_search_visibility(toy,'Дерев’яний потяг');
      execute 'reset role';
      perform set_config('request.jwt.claim.sub','',true);
      perform set_config('request.jwt.claims','{}',true);
      perform set_config('request.headers','{}',true);
      execute 'set local role anon';
      if not exists(select 1 from public.search_engine_toy(toy)) then
        raise exception 'Opted-in sale was not public before reservation';
      end if;
      execute 'reset role';
    end if;

    perform set_config('request.jwt.claim.sub',buyer::text,true);
    perform set_config('request.jwt.claims',jsonb_build_object('session_id',buyer_session)::text,true);
    perform set_config('request.headers','{"x-toytown-guardian":"buyer fixture token"}',true);
    execute 'set local role authenticated';
    agreement := public.create_exchange_agreement(conversation,'Fixture handover');
    execute 'reset role';

    perform set_config('request.jwt.claim.sub',seller::text,true);
    perform set_config('request.jwt.claims',jsonb_build_object('session_id',seller_session)::text,true);
    perform set_config('request.headers','{"x-toytown-guardian":"seller fixture token"}',true);
    execute 'set local role authenticated';
    perform public.accept_exchange_agreement(agreement);

    perform set_config('request.headers','{}',true);
    begin
      perform public.confirm_exchange_handover(agreement);
      raise exception 'Signed-in account confirmed % without adult PIN',kind;
    exception when insufficient_privilege then null;
    end;
    perform set_config('request.headers','{"x-toytown-guardian":"seller fixture token"}',true);
    perform public.confirm_exchange_handover(agreement);
    perform public.confirm_exchange_handover(agreement);
    if not exists(select 1 from public.exchange_agreements where id=agreement and status='accepted'
                  and proposer_confirmed_at is null and receiver_confirmed_at is not null) then
      raise exception 'One family completed % or failed to record its own confirmation',kind;
    end if;

    -- A visitor without the PIN must still see the toy in the app while reserved.
    perform set_config('request.jwt.claim.sub',buyer::text,true);
    perform set_config('request.jwt.claims',jsonb_build_object('session_id',buyer_session)::text,true);
    perform set_config('request.headers','{}',true);
    if not exists(select 1 from public.public_listings where id=toy)
       or not exists(select 1 from public.family_shop_listings(seller_family) where id=toy) then
      raise exception 'One family hid % from the app feed or shop',kind;
    end if;
    execute 'reset role';

    perform set_config('request.jwt.claim.sub','',true);
    perform set_config('request.jwt.claims','{}',true);
    execute 'set local role anon';
    if exists(select 1 from public.search_engine_toy(toy))
       or exists(select 1 from public.search_engine_toys() where id=toy) then
      raise exception 'Reserved % exposed by anonymous catalogue',kind;
    end if;
    execute 'reset role';

    perform set_config('request.jwt.claim.sub',buyer::text,true);
    perform set_config('request.jwt.claims',jsonb_build_object('session_id',buyer_session)::text,true);
    perform set_config('request.headers','{"x-toytown-guardian":"buyer fixture token"}',true);
    execute 'set local role authenticated';
    perform public.confirm_exchange_handover(agreement);
    if not exists(select 1 from public.exchange_agreements where id=agreement and status='completed'
                  and proposer_confirmed_at is not null and receiver_confirmed_at is not null) then
      raise exception 'Completed % not retained in buyer guardian history',kind;
    end if;
    perform set_config('request.jwt.claim.sub',seller::text,true);
    perform set_config('request.jwt.claims',jsonb_build_object('session_id',seller_session)::text,true);
    perform set_config('request.headers','{"x-toytown-guardian":"seller fixture token"}',true);
    if not exists(select 1 from public.exchange_agreements where id=agreement and status='completed') then
      raise exception 'Completed % not retained in seller guardian history',kind;
    end if;
    perform set_config('request.headers','{}',true);
    if not exists(select 1 from public.listings where id=toy and status='archived' and deleted_at is null)
       or exists(select 1 from public.public_listings where id=toy)
       or exists(select 1 from public.family_shop_listings(seller_family) where id=toy)
       or exists(select 1 from public.exchange_agreements where id=agreement) then
      raise exception 'Completed % not archived, still on a shelf/feed, or history not PIN scoped',kind;
    end if;
    execute 'reset role';

    perform set_config('request.jwt.claim.sub','',true);
    perform set_config('request.jwt.claims','{}',true);
    execute 'set local role anon';
    if exists(select 1 from public.search_engine_toy(toy))
       or exists(select 1 from public.search_engine_toys() where id=toy) then
      raise exception 'Completed % exposed by anonymous catalogue',kind;
    end if;
    execute 'reset role';
    if exists(select 1 from private.listing_search_visibility where listing_id=toy) then
      raise exception 'Archived % retained its SEO opt-in',kind;
    end if;
  end loop;
end;
$$;
select 'two-family sale and exchange handover visibility tests passed' as result;
rollback;
