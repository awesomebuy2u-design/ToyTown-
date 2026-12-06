-- Web discovery is separate from in-app publication and starts with no opted-in rows.
create table private.listing_search_visibility (
  listing_id uuid primary key references public.listings(id) on delete cascade,
  public_title text not null check (char_length(public_title) between 3 and 80)
);
alter table private.listing_search_visibility enable row level security;
revoke all on private.listing_search_visibility from public, anon, authenticated;

-- The signed-in catalogue stays unchanged. Logged-out clients cannot bypass
-- the minimal web projection by querying an old catalogue REST route.
revoke select on public.listings, public.public_listings from public, anon;
create policy search_projection_only_for_anon on public.listings
  as restrictive for select to anon using (false);

create view private.search_engine_toy_projection as
  select l.id, v.public_title as title, l.price::numeric as price, l.condition::text as condition
  from private.listing_search_visibility v
  join public.listings l on l.id = v.listing_id
  where l.status = 'approved' and l.deleted_at is null
    and l.condition = 'used' and l.deal_type = 'sale' and l.price > 0
    and not exists (
      select 1 from public.exchange_agreements a
      where a.listing_id = l.id and a.status in ('accepted', 'completed')
    );
revoke all on private.search_engine_toy_projection from public, anon, authenticated;

create function public.search_engine_toys()
returns table(id uuid, title text, price numeric, condition text)
language sql stable security definer set search_path = '' as $$
  select s.id, s.title, s.price, s.condition
  from private.search_engine_toy_projection s order by s.id;
$$;
create function public.search_engine_toy(listing_id uuid)
returns table(id uuid, title text, price numeric, condition text)
language sql stable security definer set search_path = '' as $$
  select s.id, s.title, s.price, s.condition
  from private.search_engine_toy_projection s where s.id = $1;
$$;
revoke all on function public.search_engine_toys(), public.search_engine_toy(uuid) from public;
grant execute on function public.search_engine_toys(), public.search_engine_toy(uuid) to anon, authenticated;

create function public.listing_search_public_title(listing_id uuid)
returns text language plpgsql stable security definer set search_path = '' as $$
begin
  if auth.uid() is null or not private.guardian_valid() or not exists (
    select 1 from public.listings l where l.id = $1 and public.is_family_guardian(l.family_id)
  ) then
    raise insufficient_privilege;
  end if;
  return (select v.public_title from private.listing_search_visibility v where v.listing_id = $1);
end;
$$;
revoke all on function public.listing_search_public_title(uuid) from public, anon;
grant execute on function public.listing_search_public_title(uuid) to authenticated;

create function public.set_listing_search_visibility(listing_id uuid, public_title text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  target public.listings%rowtype;
  clean_title text := btrim(public_title);
begin
  if auth.uid() is null or not private.guardian_valid() then
    raise insufficient_privilege;
  end if;

  select l.* into target from public.listings l
  where l.id = $1 and public.is_family_guardian(l.family_id) for update;
  if not found then raise insufficient_privilege; end if;

  if public_title is null then
    delete from private.listing_search_visibility v where v.listing_id = $1;
    return;
  end if;

  if target.status <> 'approved' or target.deleted_at is not null or
     target.condition <> 'used' or target.deal_type <> 'sale' or coalesce(target.price, 0) <= 0 or
     exists (select 1 from public.exchange_agreements a
             where a.listing_id = target.id and a.status in ('accepted', 'completed'))
  then
    raise exception 'Only available used toys for sale can be published to web search' using errcode = '22023';
  end if;

  -- Reject obvious contact details. The guardian still reviews the text:
  -- a filter cannot reliably distinguish a person's name from a toy name.
  if char_length(clean_title) not between 3 and 80 or
     clean_title !~ '^[[:alnum:] .,''’()+/&–-]+$' or
     clean_title ~* '[[:alnum:]]\.[[:alpha:]]{2,}' or
     char_length(regexp_replace(clean_title, '[^0-9]', '', 'g')) >= 9
  then
    raise exception 'Use a short toy title without contact details or links' using errcode = '22023';
  end if;
  insert into private.listing_search_visibility values (target.id, clean_title)
  on conflict on constraint listing_search_visibility_pkey
  do update set public_title = excluded.public_title;
end;
$$;
revoke all on function public.set_listing_search_visibility(uuid,text) from public, anon;
grant execute on function public.set_listing_search_visibility(uuid,text) to authenticated;

-- An archived, rejected or repurposed listing requires new opt-in if reopened.
create function private.clear_ineligible_listing_search_visibility()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status <> 'approved' or new.deleted_at is not null or new.condition <> 'used'
     or new.deal_type <> 'sale' or coalesce(new.price, 0) <= 0 then
    delete from private.listing_search_visibility where listing_id = new.id;
  end if;
  return new;
end;
$$;
revoke all on function private.clear_ineligible_listing_search_visibility() from public, anon, authenticated;
create trigger clear_ineligible_listing_search_visibility
after update of status, deleted_at, condition, deal_type, price on public.listings
for each row execute function private.clear_ineligible_listing_search_visibility();

notify pgrst, 'reload schema';
