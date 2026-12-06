begin;
do $$
declare
  buyer uuid; seller uuid; buyer_family uuid; seller_family uuid;
  bs uuid := gen_random_uuid(); ss uuid := gen_random_uuid();
  bd uuid := gen_random_uuid(); sd uuid := gen_random_uuid();
  bt text := 'fixture-recipient-token'; st text := 'fixture-sender-token';
  toy uuid; convo uuid;
  event record; old_event record;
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
    values(seller_family,'Fixture toy','used','exchange','Полтава','approved') returning id into toy;
  insert into public.family_conversations(family_a,family_b,listing_id)
    values(least(buyer_family,seller_family),greatest(buyer_family,seller_family),toy) returning id into convo;

  perform set_config('request.jwt.claim.sub',buyer::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',bs)::text,true);
  perform set_config('request.headers','{}',true);
  execute 'set local role authenticated';
  begin
    perform public.enable_chat_push(bd,bt);
    raise exception 'Consent without PIN unexpectedly enrolled a device';
  exception when insufficient_privilege then null; end;
  begin
    perform public.claim_chat_push();
    raise exception 'Authenticated client could claim registrations';
  exception when insufficient_privilege then null; end;
  if public.refresh_chat_push(bd,bt) then raise exception 'Refresh unexpectedly enrolled a device'; end if;
  perform set_config('request.headers','{"x-toytown-guardian":"buyer test consent"}',true);
  perform public.enable_chat_push(bd,bt);
  execute 'reset role';

  perform set_config('request.jwt.claim.sub',seller::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',ss)::text,true);
  perform set_config('request.headers','{"x-toytown-guardian":"seller test consent"}',true);
  execute 'set local role authenticated';
  perform public.enable_chat_push(sd,st);
  if public.refresh_chat_push(bd,st) then raise exception 'Other family could refresh recipient device'; end if;
  perform public.disable_chat_push(bd);
  insert into public.family_messages(conversation_id,sender_user_id,body)
    values(convo,seller,'fixture private message');
  execute 'reset role';

  execute 'set local role service_role';
  select * into strict old_event from public.claim_chat_push();
  if old_event.device_id<>bd or old_event.registration<>bt then raise exception 'Wrong recipient or registration'; end if;
  if exists(select 1 from public.claim_chat_push()) then raise exception 'Double claim during lease'; end if;
  execute 'reset role';

  execute 'set local role authenticated';
  insert into public.family_messages(conversation_id,sender_user_id,body)
    values(convo,seller,'fixture more private text');
  execute 'reset role';
  execute 'set local role service_role';
  perform public.finish_chat_push(bd,old_event.event_id,old_event.lease_id,'sent',bt);
  select * into strict event from public.claim_chat_push();
  if event.event_id=old_event.event_id then raise exception 'Lost notification queued under an old lease'; end if;
  execute 'reset role';

  perform set_config('request.jwt.claim.sub',buyer::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',bs)::text,true);
  perform set_config('request.headers','{}',true);
  execute 'set local role authenticated';
  if not public.refresh_chat_push(bd,'fixture-rotated-token') then raise exception 'Existing opt-in failed to refresh'; end if;
  execute 'reset role';
  execute 'set local role service_role';
  perform public.finish_chat_push(bd,event.event_id,event.lease_id,'invalid_token',bt);
  execute 'reset role';
  execute 'set local role authenticated';
  if not public.refresh_chat_push(bd,'fixture-rotated-token') then raise exception 'Stale response removed rotated token'; end if;
  perform public.disable_chat_push(bd);
  execute 'reset role';

  perform set_config('request.jwt.claim.sub',seller::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('session_id',ss)::text,true);
  perform set_config('request.headers','{"x-toytown-guardian":"seller test consent"}',true);
  execute 'set local role authenticated';
  insert into public.family_messages(conversation_id,sender_user_id,body)
    values(convo,seller,'fixture after opt out');
  execute 'reset role';
  if exists(select 1 from private.chat_push_outbox q where q.device_id in(bd,sd)) then
    raise exception 'Notification enqueued for sender or opted-out recipient';
  end if;
  delete from auth.sessions where id=ss;
  if exists(select 1 from private.chat_push_devices where id=sd) then raise exception 'Logout did not revoke enrollment'; end if;
end
$$;
rollback;
select 'chat push: opt-in, recipient isolation, leases, rotation, opt-out, logout ok' as result;
