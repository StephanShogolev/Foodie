create function public.foodie_register_restaurant(
  restaurant_name text, restaurant_cuisine text, restaurant_address text,
  delivery_minutes integer, delivery_fee_cents integer
) returns uuid language plpgsql security definer set search_path = '' as $$
declare
  staff_id uuid := auth.uid();
  saved_id uuid;
begin
  if staff_id is null or coalesce(auth.jwt()->>'is_anonymous', 'false') = 'true' then
    raise insufficient_privilege using message = 'Sign in with an email account to register a restaurant.';
  end if;

  restaurant_name := btrim(restaurant_name);
  restaurant_cuisine := btrim(restaurant_cuisine);
  restaurant_address := btrim(restaurant_address);
  if restaurant_name is null or length(restaurant_name) not between 1 and 120
    or restaurant_cuisine is null or length(restaurant_cuisine) not between 1 and 80
    or restaurant_address is null or length(restaurant_address) not between 4 and 240
    or delivery_minutes is null or delivery_minutes not between 1 and 240
    or delivery_fee_cents is null or delivery_fee_cents not between 0 and 10000 then
    raise invalid_parameter_value using message = 'Check the restaurant details and delivery settings.';
  end if;

  -- Serialize retries for this account, including submissions from two devices.
  perform pg_advisory_xact_lock(hashtextextended('foodie-register-restaurant:' || staff_id::text, 0));
  select r.id into saved_id
  from public.restaurants r
  join public.restaurant_members m on m.restaurant_id = r.id
  where m.user_id = staff_id
    and lower(r.name) = lower(restaurant_name)
    and lower(r.address) = lower(restaurant_address)
  order by r.id
  limit 1;

  if found then
    return saved_id;
  end if;

  insert into public.restaurants (name, cuisine, address, delivery_minutes, delivery_fee_cents, active)
  values (restaurant_name, restaurant_cuisine, restaurant_address, delivery_minutes, delivery_fee_cents, false)
  returning id into saved_id;

  insert into public.restaurant_members (restaurant_id, user_id)
  values (saved_id, staff_id);

  return saved_id;
end $$;

revoke all on function public.foodie_register_restaurant(text, text, text, integer, integer) from public, anon;
grant execute on function public.foodie_register_restaurant(text, text, text, integer, integer) to authenticated;
