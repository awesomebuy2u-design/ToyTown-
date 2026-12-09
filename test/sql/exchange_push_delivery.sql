begin;
do $$
declare
  buyer uuid; seller uuid; buyer_family uuid; seller_family uuid;
  bs uuid := gen_random_uuid(); ss uuid := gen_random_uuid();
  bd uuid := gen_random_uuid(); sd uuid := gen_random_uuid(); solo uuid := gen_random_uuid();
  bt text := 'fixture-buyer-exchange-token'; st text := 'fixture-seller-exchange-token';
  toy uuid; convo uuid; first_id uuid; second_id uuid; event record;
begin
  if current_setting('toytown.isolated_test_database',true) is distinct from 'on' then
    raise exception 'Isolated fixture required';
  end if;
  select user_id,family_id into strict buyer,buyer_family from public.family_members order by family_id limit 1;
  select user_id,family_id into strict seller,seller_family from public.family_members where family_id<>buyer_family limit 1;
  insert into auth.sessions(id,user_id) values(bs,buyer),(ss,seller);
  insert into private.guardian_sessions(session_id,user_id,token_digest,active_until,expires_at) values
    (bs,buyer,extensions.digest('buyer test consent','sha256'),now()+interval '20 minutes',now()+interval '1 hour'),
    (ss,seller,extensions.digest('seller test consent','sha256'),now()+interval '20 minutes',now()+interval '1 hour');
  insert into public.listings(family_id,title,condition,deal_type,city,status)
    values(seller_family,'Exchange fixture','used','exchange','Полтава','approved') returning id into toy;
  insert into public.family_conversations(family_a,family_b,listing_id)
    values(least(buyer_family,seller_family),greatest(buyer_family,seller_family),toy) returning id into convo;

  perform set_config('request.jwt.claim.sub',seller::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',ss)::text,true);
  perform set_config('request.headers','{"x-toytown-guardian":"seller test consent"}',true);
  execute 'set local role authenticated';
  perform public.enable_chat_push(sd,st);
  perform public.enable_chat_push(solo,'fixture-chat-only-token');
  execute 'reset role';

  perform set_config('request.jwt.claim.sub',buyer::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',bs)::text,true);
  perform set_config('request.headers','{"x-toytown-guardian":"buyer test consent"}',true);
  execute 'set local role authenticated';
  perform public.enable_chat_push(bd,bt);
  if not public.set_exchange_push(bd,true) then raise exception 'Could not opt sender in'; end if;
  if public.set_exchange_push(sd,true) then raise exception 'A different account could enable recipient'; end if;
  first_id := public.create_exchange_agreement(convo,'No exchange push before recipient consents');
  execute 'reset role';
  if exists(select 1 from private.exchange_push_outbox) then raise exception 'Push without consent'; end if;

  perform set_config('request.jwt.claim.sub',seller::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',ss)::text,true);
  perform set_config('request.headers','{}',true);
  execute 'set local role authenticated';
  begin
    perform public.set_exchange_push(sd,true);
    raise exception 'Exchange consent without PIN';
  exception when insufficient_privilege then null; end;
  begin
    perform public.claim_exchange_push();
    raise exception 'Client could claim exchange push registrations';
  exception when insufficient_privilege then null; end;
  perform set_config('request.headers','{"x-toytown-guardian":"seller test consent"}',true);
  if not public.set_exchange_push(sd,true) then raise exception 'Could not opt recipient in'; end if;
  execute 'reset role';

  perform set_config('request.jwt.claim.sub',buyer::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',bs)::text,true);
  perform set_config('request.headers','{}',true);
  execute 'set local role authenticated';
  begin
    perform public.create_exchange_agreement(convo,'No PIN');
    raise exception 'Proposal could be sent without PIN';
  exception when insufficient_privilege then null; end;
  execute 'reset role';
  if exists(select 1 from private.exchange_push_outbox) then raise exception 'PIN-less push'; end if;

  perform set_config('request.headers','{"x-toytown-guardian":"buyer test consent"}',true);
  execute 'set local role authenticated';
  insert into public.family_messages(conversation_id,sender_user_id,body) values(convo,buyer,'Separate chat alert');
  first_id := public.create_exchange_agreement(convo,'First valid proposal');
  execute 'reset role';
  if not exists(select 1 from private.chat_push_outbox where device_id=sd) then raise exception 'Chat event lost'; end if;
  execute 'set local role service_role';
  select * into strict event from public.claim_exchange_push();
  if event.device_id<>sd or event.registration<>st then raise exception 'Wrong exchange recipient'; end if;
  if exists(select 1 from public.claim_exchange_push()) then raise exception 'Duplicate lease'; end if;
  execute 'reset role';

  execute 'set local role authenticated';
  second_id := public.create_exchange_agreement(convo,'Second valid proposal');
  perform public.cancel_exchange_agreement(second_id);
  execute 'reset role';
  execute 'set local role service_role';
  perform public.finish_exchange_push(sd,event.event_id,event.lease_id,'sent',st);
  execute 'reset role';
  if not exists(select 1 from private.exchange_push_outbox where agreement_id=second_id) then raise exception 'Stale finish removed new event'; end if;
  execute 'set local role service_role';
  if exists(select 1 from public.claim_exchange_push()) then raise exception 'Cancelled proposals should not be sent'; end if;
  execute 'reset role';

  execute 'set local role authenticated';
  perform public.create_exchange_agreement(convo,'Valid before opt-out');
  execute 'reset role';
  perform set_config('request.jwt.claim.sub',seller::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',ss)::text,true);
  perform set_config('request.headers','{}',true);
  execute 'set local role authenticated';
  if not public.set_exchange_push(sd,false) then raise exception 'Opt-out should work without PIN'; end if;
  execute 'reset role';
  if exists(select 1 from private.exchange_push_outbox) then raise exception 'Opt-out left exchange queued'; end if;
  if not exists(select 1 from private.chat_push_outbox where device_id=sd) then raise exception 'Exchange opt-out removed chat'; end if;
end $$;
rollback;
select 'exchange push: separate consent, recipient, queue and leases; PIN, cancellation and opt-out verified' as result;
