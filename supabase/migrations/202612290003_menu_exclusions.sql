create function public.foodie_update_menu_exclusions(
  restaurant_uuid uuid, item_uuid uuid, exclusions text[]
) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (
    select 1 from public.restaurant_members m
    where m.restaurant_id = restaurant_uuid and m.user_id = auth.uid()
  ) then
    raise insufficient_privilege using message = 'You cannot edit this restaurant’s menu.';
  end if;
  if exclusions is null or cardinality(exclusions) > 20 or exists (
    select 1 from unnest(exclusions) as item(name)
    where name is null or length(btrim(name)) not between 1 and 120
  ) then
    raise invalid_parameter_value using message = 'Use up to 20 ingredient names of 1–120 characters.';
  end if;

  update public.menu_items
  set removable_ingredients = array(
    select distinct btrim(name) from unnest(exclusions) as item(name) order by btrim(name)
  )
  where id = item_uuid and restaurant_id = restaurant_uuid;
  if not found then
    raise invalid_parameter_value using message = 'Dish not found in this restaurant.';
  end if;
end $$;

revoke all on function public.foodie_update_menu_exclusions(uuid, uuid, text[]) from public, anon;
grant execute on function public.foodie_update_menu_exclusions(uuid, uuid, text[]) to authenticated;
