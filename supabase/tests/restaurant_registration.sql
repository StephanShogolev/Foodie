begin;
set local plpgsql.check_asserts = on;
insert into auth.users(id,email) values
  ('69814c19-559b-4b9b-8ed6-5a6c554ba7ae','restaurant-registration-owner@example.test'),
  ('d4ea9e69-a157-469a-8d16-09f52981a38a','restaurant-registration-outsider@example.test');

set local role authenticated;
select set_config('request.jwt.claim.sub','69814c19-559b-4b9b-8ed6-5a6c554ba7ae',true);
do $$
declare
  restaurant_id uuid;
begin
  begin
    perform public.foodie_register_restaurant('Draft','Italian','12 Test Street',0,320);
    raise exception 'Accepted invalid delivery time';
  exception when invalid_parameter_value then null;
  end;

  restaurant_id := public.foodie_register_restaurant(' Draft Kitchen ',' Italian ',' 12 Test Street ',30,320);
  assert public.foodie_register_restaurant('draft kitchen','Italian','12 TEST STREET',30,320) = restaurant_id,
    'Retry should return the original restaurant';
  assert (select name = 'Draft Kitchen' and cuisine = 'Italian' and address = '12 Test Street'
    and delivery_minutes = 30 and delivery_fee_cents = 320 and not active
    from public.restaurants where id = restaurant_id), 'Incorrect draft details';
  assert (select count(*) = 1 from public.restaurant_members), 'Expected only one membership after retry';
  perform set_config('foodie_test.restaurant',restaurant_id::text,true);
end $$;

select set_config('request.jwt.claim.sub','d4ea9e69-a157-469a-8d16-09f52981a38a',true);
do $$
declare
  original_id uuid := current_setting('foodie_test.restaurant')::uuid;
  other_id uuid;
begin
  assert not exists(select from public.restaurants where id = original_id), 'Draft visible to another account';
  other_id := public.foodie_register_restaurant('Draft Kitchen','Italian','12 Test Street',30,320);
  assert other_id <> original_id, 'Registration let another account claim the original draft';
  assert not exists(select from public.restaurant_members m where m.restaurant_id = original_id),
    'Another account received membership through registration';
end $$;

reset role;
set local role anon;
do $$
begin
  assert not exists(select from public.restaurants where id = current_setting('foodie_test.restaurant')::uuid),
    'Draft visible to guest';
  assert not has_function_privilege('anon','public.foodie_register_restaurant(text,text,text,integer,integer)','execute'),
    'Guest can execute the registration RPC';
end $$;
rollback;
