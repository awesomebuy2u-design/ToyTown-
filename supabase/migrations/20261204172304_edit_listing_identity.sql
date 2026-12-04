-- Guardians can fix matching metadata on their listings without replacing or republishing them.
create function private.edit_listing_identity(target_listing uuid, toy_brand text, manufacturer_article text)
returns void language plpgsql security definer set search_path = '' as $$
declare clean_brand text := btrim(coalesce(toy_brand,'')); clean_article text := btrim(coalesce(manufacturer_article,''));
begin
  if auth.uid() is null or not private.guardian_valid() then
    raise insufficient_privilege;
  end if;
  if char_length(clean_brand) > 80 or char_length(clean_article) > 80 or
    clean_brand ~ '[[:cntrl:]]' or clean_article ~ '[[:cntrl:]]' then
    raise exception 'Invalid brand or article' using errcode = '22023';
  end if;
  update public.listings as l set brand = nullif(clean_brand,''), model_code = nullif(clean_article,'')
    where l.id = target_listing and l.deleted_at is null and public.is_family_guardian(l.family_id);
  if not found then
    raise insufficient_privilege;
  end if;
end;
$$;
revoke all on function private.edit_listing_identity(uuid,text,text) from public,anon;
grant execute on function private.edit_listing_identity(uuid,text,text) to authenticated;

create function public.edit_listing_identity(target_listing uuid, toy_brand text, manufacturer_article text)
returns void language sql security invoker set search_path = '' as $$
  select private.edit_listing_identity(target_listing,toy_brand,manufacturer_article);
$$;
revoke all on function public.edit_listing_identity(uuid,text,text) from public,anon;
grant execute on function public.edit_listing_identity(uuid,text,text) to authenticated;
notify pgrst, 'reload schema';
