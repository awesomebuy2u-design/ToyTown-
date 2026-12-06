-- No chat contents, listing details, or sender identifiers leave the database.
create table private.chat_push_devices (
  id uuid primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  auth_session uuid not null references auth.sessions(id) on delete cascade,
  token text not null unique check (length(token) between 16 and 4096),
  expires_at timestamptz not null
);
create index chat_push_devices_user_idx on private.chat_push_devices(user_id);
create table private.chat_push_outbox (
  device_id uuid primary key references private.chat_push_devices(id) on delete cascade,
  recipient_family uuid not null references public.families(id) on delete cascade,
  event_id uuid not null default gen_random_uuid(),
  queued_at timestamptz not null default now(),
  available_at timestamptz not null default now(),
  lease_id uuid,
  attempts smallint not null default 0
);
create index chat_push_outbox_pending_idx on private.chat_push_outbox(available_at);
revoke all on private.chat_push_devices,private.chat_push_outbox from public,anon,authenticated;

create function public.enable_chat_push(device uuid, registration text)
returns void language plpgsql security definer set search_path='' as $$
begin
  if not private.guardian_valid() then raise exception 'Guardian PIN required' using errcode='42501'; end if;
  if device is null or registration is null
      or length(registration) not between 16 and 4096
      or registration !~ '^[A-Za-z0-9_:-]+$' then
    raise exception 'Invalid push registration';
  end if;
  if not exists(select 1 from public.family_members m where m.user_id=auth.uid()
                and public.is_family_guardian(m.family_id)) then
    raise exception 'A family guardian is required';
  end if;
  -- One token belongs to one opted-in authorization, including after reinstall.
  insert into private.chat_push_devices as d (id,user_id,auth_session,token,expires_at)
  values(device,auth.uid(),private.guardian_session_id(),registration,now()+interval '45 days')
  on conflict(token) do update set id=excluded.id,user_id=excluded.user_id,
      auth_session=excluded.auth_session,expires_at=excluded.expires_at
    where d.id=excluded.id and d.user_id=excluded.user_id
      and d.auth_session=excluded.auth_session;
  if not found then raise exception 'Existing push registration must be reset locally'; end if;
end
$$;

-- Updates an *existing* opt-in from the same authenticated session. Cannot
-- enroll an installation, move it between accounts, or reveal a token.
create function public.refresh_chat_push(device uuid, registration text)
returns boolean language plpgsql security definer set search_path='' as $$
begin
  if auth.uid() is null or registration is null
      or length(registration) not between 16 and 4096
      or registration !~ '^[A-Za-z0-9_:-]+$' then return false; end if;
  update private.chat_push_devices d set token=registration,expires_at=now()+interval '45 days'
    where d.id=device and d.user_id=auth.uid() and d.auth_session=private.guardian_session_id()
      and exists(select 1 from public.family_members m where m.user_id=d.user_id
                 and public.is_family_guardian(m.family_id));
  return found;
exception when unique_violation then return false;
end
$$;

-- Disabling requires only the matching signed-in session: privacy controls may
-- always be revoked, including during logout or after the PIN session expires.
create function public.disable_chat_push(device uuid)
returns void language sql security definer set search_path='' as $$
  delete from private.chat_push_devices d where d.id=device and d.user_id=auth.uid()
    and d.auth_session=private.guardian_session_id()
$$;

create function private.enqueue_chat_push() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  insert into private.chat_push_outbox as q(device_id, recipient_family)
  select d.id, m.family_id
  from public.family_conversations c
  join public.family_members m on m.family_id in (c.family_a,c.family_b)
  join private.chat_push_devices d on d.user_id=m.user_id
  where c.id=new.conversation_id and d.expires_at>now()
    and new.sender_user_id<>d.user_id and exists(
      select 1 from public.family_members sender
      where sender.user_id=new.sender_user_id and sender.family_id in (c.family_a,c.family_b)
    ) and not exists(
      select 1 from public.family_members sender
      where sender.user_id=new.sender_user_id and sender.family_id=m.family_id
    )
  on conflict(device_id) do update set recipient_family=excluded.recipient_family,
    event_id=excluded.event_id,queued_at=excluded.queued_at,available_at=excluded.available_at,
    lease_id=null,attempts=0;
  return new;
end
$$;
create trigger enqueue_chat_push after insert on public.family_messages
for each row execute function private.enqueue_chat_push();

-- Only the sender service can claim deliveries. SKIP LOCKED and an expiring
-- lease prevent parallel workers from reading the same ready event.
create function public.claim_chat_push() returns table(
  device_id uuid,event_id uuid,lease_id uuid,registration text
) language plpgsql security definer set search_path='' as $$
begin
  delete from private.chat_push_devices d where d.expires_at<=now();
  delete from private.chat_push_outbox q where q.queued_at<now()-interval '15 minutes'
    or q.attempts>=5 or not exists (
      select 1 from private.chat_push_devices d join public.family_members m on m.user_id=d.user_id
      where d.id=q.device_id and m.family_id=q.recipient_family
    );
  return query with ready as (
    select q.device_id from private.chat_push_outbox q
    where q.available_at<=now()
    order by q.available_at limit 50 for update of q skip locked
  ), leased as (
    update private.chat_push_outbox q
    set lease_id=gen_random_uuid(),available_at=now()+interval '2 minutes',attempts=q.attempts+1
    from ready r where r.device_id=q.device_id
    returning q.device_id,q.event_id,q.lease_id
  )
  select q.device_id,q.event_id,q.lease_id,d.token
  from leased q join private.chat_push_devices d on d.id=q.device_id;
end
$$;

create function public.finish_chat_push(
  device uuid, event uuid, lease uuid, outcome text, registration text
) returns void language plpgsql security definer set search_path='' as $$
begin
  if outcome not in ('sent','invalid_token','retry','discard') or outcome is null then
    raise exception 'Unknown delivery outcome';
  end if;
  if outcome='retry' then return; end if;
  delete from private.chat_push_outbox q where q.device_id=device and q.event_id=event and q.lease_id=lease;
  -- An invalid-token response must not remove an enrollment refreshed since claim.
  if found and outcome='invalid_token' then
    delete from private.chat_push_devices d where d.id=device and d.token=registration;
  end if;
end
$$;

revoke all on function private.enqueue_chat_push() from public,anon,authenticated;
revoke all on function public.enable_chat_push(uuid,text),public.refresh_chat_push(uuid,text),
  public.disable_chat_push(uuid) from public,anon,authenticated;
grant execute on function public.enable_chat_push(uuid,text),public.refresh_chat_push(uuid,text),
  public.disable_chat_push(uuid) to authenticated;
revoke all on function public.claim_chat_push(),public.finish_chat_push(uuid,uuid,uuid,text,text)
  from public,anon,authenticated;
grant execute on function public.claim_chat_push(),public.finish_chat_push(uuid,uuid,uuid,text,text)
  to service_role;
notify pgrst,'reload schema';
