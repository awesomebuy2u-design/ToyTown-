alter table public.partner_products add column if not exists image_url text;

-- Preserve the original RPCs for older Android builds and feed jobs.
create function public.partner_offers_v2(
  target_listing uuid default null, search_term text default '',
  page_offset integer default 0, target_store uuid default null
)
returns table(id uuid, store text, title text, brand text, model text,
  price_kopiykas integer, affiliate_url text, allowed_host text,
  checked_at timestamptz, in_stock boolean, image_url text)
language sql stable security invoker set search_path = '' as $$
  select p.id,s.name,p.title,p.brand,p.model_code,p.price_kopiykas,
    p.product_url,s.offer_host,p.checked_at,p.in_stock,p.image_url
  from public.partner_products p join public.partner_stores s on s.id=p.store_id
  where (select private.guardian_valid())
    and (target_store is null or p.store_id=target_store)
    and p.is_active and s.is_active and p.in_stock and p.price_kopiykas>0
    and p.checked_at between now()-interval '24 hours' and now()
    and p.product_url like 'https://%/%'
    and lower(split_part(substr(p.product_url,9),'/',1))=s.offer_host
    and (target_listing is null or exists(select 1 from public.listings l
      where l.id=target_listing and l.status='approved' and l.deleted_at is null
        and l.condition='used'
        and nullif(lower(btrim(l.brand)), '')=lower(btrim(p.brand))
        and nullif(lower(btrim(l.model_code)), '')=lower(btrim(p.model_code))))
    and (coalesce(search_term,'')='' or strpos(lower(p.title||' '||s.name), lower(left(search_term,80)))>0)
  order by p.price_kopiykas,p.id limit 30 offset greatest(coalesce(page_offset,0),0)
$$;
revoke all on function public.partner_offers_v2(uuid,text,integer,uuid) from public,anon;
grant execute on function public.partner_offers_v2(uuid,text,integer,uuid) to authenticated;

create function public.partner_storefronts()
returns table(id uuid, name text)
language sql stable security invoker set search_path = '' as $$
  select s.id,s.name from public.partner_stores s
  where (select private.guardian_valid()) and s.is_active and s.offer_host is not null
  order by s.name,s.id limit 100
$$;
revoke all on function public.partner_storefronts() from public,anon;
grant execute on function public.partner_storefronts() to authenticated;

-- Use the existing atomic refresh and provenance checks before accepting images.
create function public.replace_partner_catalog(target_store uuid, observed_at timestamptz, offers jsonb)
returns integer language plpgsql security invoker set search_path = '' as $$
declare quantity integer;
begin
  quantity := public.replace_partner_feed(target_store,observed_at,offers);
  if quantity > 0 then
    update public.partner_products p set image_url = r.image
    from jsonb_to_recordset(offers) as r(source_id text, image text)
    where p.store_id=target_store and p.source_id=r.source_id and p.checked_at=observed_at;
  end if;
  return quantity;
end;
$$;
revoke all on function public.replace_partner_catalog(uuid,timestamptz,jsonb) from public,anon,authenticated;
grant execute on function public.replace_partner_catalog(uuid,timestamptz,jsonb) to service_role;
notify pgrst, 'reload schema';
