-- Separate dispatch lane and explicit per-installation opt-in. Existing chat
-- enrollments remain chat-only until a guardian enables exchange notices.
alter table private.chat_push_devices
  add column exchange_notices boolean not null default false;

create table private.exchange_push_outbox (
  device_id uuid primary key references private.chat_push_devices(id) on delete cascade,
  agreement_id uuid not null references public.exchange_agreements(id) on delete cascade,
  event_id uuid not null default gen_random_uuid(),
  queued_at timestamptz not null default now(),
  available_at timestamptz not null default now(),
  lease_id uuid,
  attempts smallint not null default 0
);
create index exchange_push_pending_idx on private.exchange_push_outbox(available_at);
create index exchange_push_agreement_idx on private.exchange_push_outbox(agreement_id);
alter table private.exchange_push_outbox enable row level security;
revoke all on private.exchange_push_outbox from public,anon,authenticated;

create function public.set_exchange_push(device uuid, enabled boolean)
returns boolean language plpgsql security definer set search_path='' as $$
begin
  if auth.uid() is null or enabled is null then return false; end if;
  if enabled and not private.guardian_valid() then
    raise insufficient_privilege using message='Guardian PIN required';
  end if;

  update private.chat_push_devices d set exchange_notices=enabled
  where d.id=device and d.user_id=auth.uid() and d.auth_session=private.guardian_session_id()
    and (not enabled or (d.expires_at>now() and exists(
      select 1 from public.family_members m where m.user_id=d.user_id
      and m.role in ('guardian','co_guardian')
    )));
  if not found then return false; end if;
  if not enabled then
    delete from private.exchange_push_outbox q where q.device_id=device;
  end if;
  return true;
end
$$;

create function private.enqueue_exchange_push() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if new.status<>'proposed' or auth.uid() is distinct from new.created_by
      or not private.guardian_valid() or not public.is_family_guardian(new.proposer_family)
      or not exists(select 1 from public.listings l where l.id=new.listing_id
        and l.family_id=new.receiver_family and l.deal_type='exchange'
        and l.status='approved' and l.deleted_at is null) then
    return new;
  end if;

  insert into private.exchange_push_outbox as q(device_id,agreement_id)
  select d.id,new.id from public.family_members m
  join private.chat_push_devices d on d.user_id=m.user_id
  where m.family_id=new.receiver_family and m.role in ('guardian','co_guardian')
    and d.exchange_notices and d.expires_at>now()
    and d.user_id<>new.created_by
    and not exists(select 1 from public.family_members sender
      where sender.family_id=new.proposer_family and sender.user_id=d.user_id)
  order by d.id
  on conflict(device_id) do update set agreement_id=excluded.agreement_id,
    event_id=excluded.event_id,queued_at=excluded.queued_at,available_at=excluded.available_at,
    lease_id=null,attempts=0;
  return new;
end
$$;
create trigger enqueue_exchange_push after insert on public.exchange_agreements
for each row execute function private.enqueue_exchange_push();

create function public.claim_exchange_push() returns table(
  device_id uuid,event_id uuid,lease_id uuid,registration text
) language plpgsql security definer set search_path='' as $$
begin
  -- Drop expired, answered/cancelled, or no-longer-authorized deliveries.
  delete from private.exchange_push_outbox q where q.queued_at<now()-interval '15 minutes'
    or q.attempts>=5 or not exists (
    select 1 from private.chat_push_devices d
    join public.exchange_agreements a on a.id=q.agreement_id
    join public.family_members m on m.user_id=d.user_id and m.family_id=a.receiver_family
    join public.listings l on l.id=a.listing_id and l.family_id=a.receiver_family
    where d.id=q.device_id and d.exchange_notices and d.expires_at>now()
      and m.role in ('guardian','co_guardian') and a.status='proposed'
      and l.status='approved' and l.deleted_at is null and l.deal_type='exchange'
      and not exists(select 1 from public.family_members sender
        where sender.family_id=a.proposer_family and sender.user_id=d.user_id)
  );
  return query with ready as (
    select q.device_id from private.exchange_push_outbox q
    where q.available_at<=now()
    order by q.available_at,q.device_id limit 50 for update of q skip locked
  ), leased as (
    update private.exchange_push_outbox q
    set lease_id=gen_random_uuid(),available_at=now()+interval '2 minutes',attempts=q.attempts+1
    from ready r where r.device_id=q.device_id
    returning q.device_id,q.event_id,q.lease_id
  )
  select q.device_id,q.event_id,q.lease_id,d.token
  from leased q join private.chat_push_devices d on d.id=q.device_id;
end
$$;

create function public.finish_exchange_push(
  device uuid, event uuid, lease uuid, outcome text, registration text
) returns void language plpgsql security definer set search_path='' as $$
begin
  if outcome not in ('sent','invalid_token','retry','discard') or outcome is null then
    raise exception 'Unknown delivery outcome';
  end if;
  if outcome='retry' then return; end if;
  delete from private.exchange_push_outbox q where q.device_id=device and q.event_id=event and q.lease_id=lease;
  if found and outcome='invalid_token' then
    delete from private.chat_push_devices d where d.id=device and d.token=registration;
  end if;
end
$$;

revoke all on function private.enqueue_exchange_push() from public,anon,authenticated;
revoke all on function public.set_exchange_push(uuid,boolean),public.claim_exchange_push(),
  public.finish_exchange_push(uuid,uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.set_exchange_push(uuid,boolean) to authenticated;
grant execute on function public.claim_exchange_push(),public.finish_exchange_push(uuid,uuid,uuid,text,text)
  to service_role;
notify pgrst,'reload schema';
