-- Keep the requested shelf through moderation, including the new fourth slot.
alter table public.listings drop constraint listings_preferred_shelf_check,
  add constraint listings_preferred_shelf_check check (preferred_shelf between 0 and 3);
alter table public.family_shop_layouts drop constraint family_shop_layouts_shelf_count_check,
  add constraint family_shop_layouts_shelf_count_check check (shelf_count between 1 and 4);

create or replace function private.valid_family_shop_layout(target_family uuid, shelves integer, positions jsonb)
returns boolean language sql stable security invoker set search_path = '' as $$
  select case when jsonb_typeof(positions) is distinct from 'object'
    or shelves is null or shelves not between 1 and 4 then false
  else not exists (
    select 1 from jsonb_each(positions) p
    where p.value::text not in (select i::text from generate_series(0, shelves - 1) i)
      or not exists (select 1 from public.listings l
        where l.id::text = p.key and l.family_id = target_family
          and l.status = 'approved' and l.deleted_at is null)
  ) end;
$$;

create or replace function private.place_approved_shelf_toy()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status = 'approved' and old.status is distinct from 'approved'
    and new.preferred_shelf is not null then
    insert into public.family_shop_layouts (family_id, shelf_count, placements)
    values (new.family_id, greatest(3, new.preferred_shelf + 1),
      jsonb_build_object(new.id::text, new.preferred_shelf))
    on conflict (family_id) do update
      set shelf_count = greatest(public.family_shop_layouts.shelf_count, new.preferred_shelf + 1),
        placements = public.family_shop_layouts.placements || excluded.placements;
  end if;
  return new;
end
$$;
