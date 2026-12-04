-- Room labels stay on-device until a guardian publishes a reviewed snapshot.
alter table public.family_shop_layouts
  add column labels jsonb not null default '[]'::jsonb;

-- Older clients can still move toys and resize a cabinet. They cannot write labels.
revoke insert, update on public.family_shop_layouts from authenticated;
grant insert (family_id, shelf_count, placements), update (shelf_count, placements)
  on public.family_shop_layouts to authenticated;
-- PostgREST upsert can include the conflict column in its UPDATE clause.
grant update (family_id) on public.family_shop_layouts to authenticated;

create function private.publish_family_shop_labels(target_shop uuid, shelf_labels jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare size integer; cleaned jsonb;
begin
  if auth.uid() is null or target_shop is null or not public.is_family_guardian(target_shop)
    or not private.guardian_valid() then
    raise insufficient_privilege;
  end if;
  if jsonb_typeof(shelf_labels) is distinct from 'array' then
    raise exception 'Invalid shelf labels' using errcode = '22023';
  end if;
  size := jsonb_array_length(shelf_labels);
  if size not between 1 and 4 or exists (
    select 1 from jsonb_array_elements(shelf_labels) as e(label)
      where jsonb_typeof(e.label) <> 'string' or char_length(e.label #>> '{}') > 24
        or (e.label #>> '{}') ~* '[[:cntrl:]@]|[0-9]{7}|https?://|www[.]'
  ) then
    raise exception 'Invalid shelf labels' using errcode = '22023';
  end if;
  select jsonb_agg(btrim(entry.label) order by entry.number) into cleaned
    from jsonb_array_elements_text(shelf_labels) with ordinality as entry(label, number);
  insert into public.family_shop_layouts (family_id, shelf_count, labels)
    values (target_shop, size, cleaned)
    on conflict (family_id) do update set
      shelf_count = greatest(public.family_shop_layouts.shelf_count, excluded.shelf_count),
      labels = excluded.labels;
end;
$$;
revoke all on function private.publish_family_shop_labels(uuid, jsonb) from public, anon;
grant execute on function private.publish_family_shop_labels(uuid, jsonb) to authenticated;

create function public.publish_family_shop_labels(target_shop uuid, shelf_labels jsonb)
returns void language sql security invoker set search_path = '' as $$
  select private.publish_family_shop_labels(target_shop, shelf_labels);
$$;
revoke all on function public.publish_family_shop_labels(uuid, jsonb) from public, anon;
grant execute on function public.publish_family_shop_labels(uuid, jsonb) to authenticated;

create or replace function private.read_family_shop_layout(target_shop uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare shelves integer; positions jsonb; titles jsonb;
begin
  if auth.uid() is null or (not public.is_family_guardian(target_shop)
    and not exists(select 1 from public.listings where family_id = target_shop
      and status = 'approved' and deleted_at is null)) then
    raise exception 'Shop unavailable' using errcode = '42501';
  end if;
  select l.shelf_count, l.placements, l.labels into shelves, positions, titles
    from public.family_shop_layouts l where family_id = target_shop;
  select coalesce(jsonb_object_agg(p.key, p.value), '{}'::jsonb) into positions
    from jsonb_each(coalesce(positions, '{}'::jsonb)) p
    join public.listings l on l.id::text = p.key and l.family_id = target_shop
      and l.status = 'approved' and l.deleted_at is null;
  select coalesce(jsonb_agg(t.label order by t.number), '[]'::jsonb) into titles
    from jsonb_array_elements(coalesce(titles, '[]'::jsonb))
      with ordinality as t(label, number)
    where t.number <= coalesce(shelves, 3);
  return jsonb_build_object('shelf_count', coalesce(shelves, 3),
    'placements', positions, 'labels', titles);
end;
$$;
notify pgrst, 'reload schema';
