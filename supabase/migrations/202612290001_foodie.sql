begin;

create type public.order_status as enum (
  'placed', 'accepted', 'preparing', 'ready', 'waiting_for_delivery_person',
  'out_for_delivery', 'delivered', 'rejected', 'canceled'
);
create type public.payment_state as enum ('pending', 'paid', 'refund_pending', 'refunded');

create table public.customer_profiles (
  user_id uuid primary key references auth.users on delete cascade,
  display_name text not null default '' check (length(display_name) <= 100),
  delivery_address text not null default '' check (length(delivery_address) <= 240)
);

create table public.restaurants (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  cuisine text not null default '',
  address text not null,
  latitude double precision check (latitude between -90 and 90),
  longitude double precision check (longitude between -180 and 180),
  delivery_minutes integer not null check (delivery_minutes between 1 and 240),
  delivery_fee_cents integer not null check (delivery_fee_cents between 0 and 10000),
  active boolean not null default true
);

create table public.restaurant_members (
  restaurant_id uuid not null references public.restaurants,
  user_id uuid not null references auth.users on delete cascade,
  primary key (restaurant_id, user_id)
);
create index restaurant_members_by_user on public.restaurant_members(user_id, restaurant_id);

create table public.menu_items (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants,
  name text not null,
  description text not null default '',
  category text not null default 'Popular',
  weight_grams integer check (weight_grams > 0),
  calories integer check (calories >= 0),
  price_cents integer not null check (price_cents between 1 and 50000),
  removable_ingredients text[] not null default '{}',
  image_url text,
  available boolean not null default true
);
create index menu_items_by_restaurant on public.menu_items(restaurant_id);

create table public.favorites (
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  restaurant_id uuid not null references public.restaurants on delete cascade,
  primary key (user_id, restaurant_id)
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  order_number bigint generated always as identity unique,
  customer_id uuid not null references auth.users,
  restaurant_id uuid not null references public.restaurants,
  checkout_key uuid not null,
  status public.order_status,
  payment_state public.payment_state not null default 'pending',
  delivery_address text not null,
  courier_note text not null default '',
  phone text not null default '',
  leave_at_door boolean not null default false,
  utensils smallint not null default 0 check (utensils between 0 and 20),
  subtotal_cents integer not null check (subtotal_cents > 0),
  delivery_fee_cents integer not null check (delivery_fee_cents >= 0),
  total_cents integer generated always as (subtotal_cents + delivery_fee_cents) stored,
  currency text not null default 'usd' check (currency = 'usd'),
  eta_at timestamptz,
  created_at timestamptz not null default now(),
  unique (customer_id, checkout_key),
  check ((status is null) = (payment_state = 'pending'))
);
create index orders_by_customer on public.orders(customer_id, created_at desc);
create index restaurant_order_queue on public.orders(restaurant_id, created_at desc) where status is not null;

create table public.order_items (
  order_id uuid not null references public.orders on delete cascade,
  line_no integer not null,
  menu_item_id uuid not null references public.menu_items,
  name text not null,
  unit_cents integer not null check (unit_cents > 0),
  quantity integer not null check (quantity between 1 and 20),
  removed_ingredients text[] not null default '{}',
  primary key (order_id, line_no)
);

create table public.order_events (
  id bigint generated always as identity primary key,
  order_id uuid not null references public.orders on delete cascade,
  status public.order_status not null,
  eta_at timestamptz,
  created_at timestamptz not null default clock_timestamp()
);
create index order_events_by_order on public.order_events(order_id, id desc);

-- These server-side tables have no client read or write grants.
create table public.billing (
  order_id uuid primary key references public.orders on delete cascade,
  checkout_input jsonb not null,
  payment_intent_id text unique,
  refund_id text unique
);

create table public.push_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  installation_id uuid not null,
  platform text not null check (platform in ('ios', 'android')),
  token text not null unique check (length(token) between 20 and 4096),
  enabled boolean not null default true,
  updated_at timestamptz not null default now(),
  unique (user_id, installation_id)
);

create table public.live_activities (
  order_id uuid not null references public.orders on delete cascade,
  device_id uuid not null references public.push_devices on delete cascade,
  activity_token text not null check (length(activity_token) between 32 and 512 and activity_token ~ '^[0-9a-f]+$'),
  primary key (order_id, device_id)
);

create table public.delivery_jobs (
  id bigint generated always as identity primary key,
  event_id bigint not null references public.order_events on delete cascade,
  channel text not null check (channel in ('push', 'live', 'refund')),
  device_id uuid references public.push_devices on delete cascade,
  job_key text not null unique,
  attempts integer not null default 0,
  next_run_at timestamptz not null default now(),
  lease_until timestamptz,
  lease_token uuid,
  finished_at timestamptz,
  last_error text,
  check ((channel = 'refund') = (device_id is null))
);
create index delivery_jobs_due on public.delivery_jobs(next_run_at, id) where finished_at is null;

alter table public.customer_profiles enable row level security;
alter table public.restaurants enable row level security;
alter table public.restaurant_members enable row level security;
alter table public.menu_items enable row level security;
alter table public.favorites enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.order_events enable row level security;
alter table public.billing enable row level security;
alter table public.push_devices enable row level security;
alter table public.live_activities enable row level security;
alter table public.delivery_jobs enable row level security;

revoke all on public.customer_profiles, public.restaurants, public.restaurant_members,
  public.menu_items, public.favorites, public.orders, public.order_items, public.order_events,
  public.billing, public.push_devices, public.live_activities, public.delivery_jobs from public, anon, authenticated;
grant select on public.restaurants, public.menu_items to anon, authenticated;
grant select on public.restaurant_members, public.orders, public.order_items, public.order_events to authenticated;
grant select, insert, update on public.customer_profiles to authenticated;
grant select, insert, delete on public.favorites to authenticated;
grant select, insert, update, delete on public.customer_profiles, public.restaurants, public.restaurant_members,
  public.menu_items, public.favorites, public.orders, public.order_items, public.order_events,
  public.billing, public.push_devices, public.live_activities, public.delivery_jobs to service_role;
grant usage, select on sequence public.orders_order_number_seq, public.order_events_id_seq, public.delivery_jobs_id_seq to service_role;

create policy profile_read on public.customer_profiles for select to authenticated using (user_id = (select auth.uid()));
create policy profile_create on public.customer_profiles for insert to authenticated with check (user_id = (select auth.uid()));
create policy profile_edit on public.customer_profiles for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy members_self on public.restaurant_members for select to authenticated using (user_id = (select auth.uid()));
create policy restaurants_public on public.restaurants for select to anon, authenticated using (active);
create policy restaurants_staff on public.restaurants for select to authenticated using (
  exists (select 1 from public.restaurant_members m where m.restaurant_id = restaurants.id)
);
create policy menu_public on public.menu_items for select to anon, authenticated using (
  available and exists (select 1 from public.restaurants r where r.id = menu_items.restaurant_id and r.active)
);
create policy menu_staff on public.menu_items for select to authenticated using (
  exists (select 1 from public.restaurant_members m where m.restaurant_id = menu_items.restaurant_id)
);
create policy favorites_read on public.favorites for select to authenticated using (user_id = (select auth.uid()));
create policy favorites_create on public.favorites for insert to authenticated with check (user_id = (select auth.uid()));
create policy favorites_delete on public.favorites for delete to authenticated using (user_id = (select auth.uid()));
create policy orders_customer on public.orders for select to authenticated using (customer_id = (select auth.uid()));
create policy orders_restaurant on public.orders for select to authenticated using (
  status is not null and exists (select 1 from public.restaurant_members m where m.restaurant_id = orders.restaurant_id)
);
create policy items_visible_order on public.order_items for select to authenticated using (
  exists (select 1 from public.orders o where o.id = order_items.order_id)
);
create policy events_visible_order on public.order_events for select to authenticated using (
  exists (select 1 from public.orders o where o.id = order_events.order_id)
);

create function public.foodie_create_checkout(
  customer uuid, request_key uuid, restaurant uuid, request_items jsonb,
  address text, note text, contact_phone text, doorstep boolean, extras smallint
) returns public.orders
language plpgsql security definer set search_path = '' as $$
declare
  result public.orders;
  venue public.restaurants;
  entry record;
  item public.menu_items;
  quantity integer;
  removed text[];
  amount integer := 0;
  normalized jsonb := '[]'::jsonb;
  request_snapshot jsonb;
begin
  if customer is null or request_key is null or restaurant is null
    or address is null or length(btrim(address)) not between 4 and 240
    or length(coalesce(note, '')) > 500 or length(coalesce(contact_phone, '')) > 32
    or extras is null or extras not between 0 and 20 or doorstep is null
    or jsonb_typeof(request_items) is distinct from 'array' then
    raise exception 'Invalid checkout details' using errcode = '22023';
  end if;
  if jsonb_array_length(request_items) not between 1 and 30 then
    raise exception 'Add between 1 and 30 cart lines' using errcode = '22023';
  end if;

  request_snapshot := jsonb_build_object(
    'restaurant', restaurant, 'items', request_items, 'address', btrim(address),
    'note', coalesce(note, ''), 'phone', coalesce(contact_phone, ''),
    'doorstep', doorstep, 'utensils', extras
  );
  perform pg_advisory_xact_lock(hashtextextended(customer::text || ':' || request_key::text, 0));
  select * into result from public.orders o where o.customer_id = customer and o.checkout_key = request_key;
  if found then
    if (select b.checkout_input from public.billing b where b.order_id = result.id) is distinct from request_snapshot then
      raise exception 'Checkout key was used with different details' using errcode = '22023';
    end if;
    return result;
  end if;

  select * into venue from public.restaurants r where r.id = restaurant and r.active for share;
  if not found then raise exception 'Restaurant is unavailable' using errcode = '22023'; end if;

  for entry in select value as data, ordinality as line_no from jsonb_array_elements(request_items) with ordinality
  loop
    if jsonb_typeof(entry.data) is distinct from 'object'
      or coalesce(entry.data->>'quantity', '') !~ '^(?:[1-9]|1[0-9]|20)$'
      or jsonb_typeof(coalesce(entry.data->'removedIngredients','[]'::jsonb)) <> 'array' then
      raise exception 'Invalid cart line' using errcode = '22023';
    end if;
    select * into item from public.menu_items m
      where m.id = (entry.data->>'menuItemId')::uuid and m.restaurant_id = restaurant and m.available for share;
    if not found then raise exception 'A menu item is unavailable' using errcode = '22023'; end if;
    quantity := (entry.data->>'quantity')::integer;
    if jsonb_array_length(coalesce(entry.data->'removedIngredients','[]'::jsonb)) > 20 then
      raise exception 'Too many removed ingredients' using errcode = '22023';
    end if;
    select coalesce(array_agg(distinct value), '{}'::text[]) into removed
      from jsonb_array_elements_text(coalesce(entry.data->'removedIngredients','[]'::jsonb));
    if array_position(removed, null) is not null or not (removed <@ item.removable_ingredients) then
      raise exception 'Invalid removed ingredients' using errcode = '22023';
    end if;
    amount := amount + quantity * item.price_cents;
    normalized := normalized || jsonb_build_array(jsonb_build_object(
      'line', entry.line_no, 'item', item.id, 'name', item.name,
      'unit', item.price_cents, 'quantity', quantity, 'removed', removed));
  end loop;
  if amount + venue.delivery_fee_cents not between 50 and 999999 then
    raise exception 'Order total outside checkout limits' using errcode = '22023';
  end if;
  insert into public.orders (
    customer_id, restaurant_id, checkout_key, delivery_address, courier_note, phone, leave_at_door,
    utensils, subtotal_cents, delivery_fee_cents
  ) values (customer, restaurant, request_key, btrim(address), coalesce(note, ''), coalesce(contact_phone, ''),
    doorstep, extras, amount, venue.delivery_fee_cents) returning * into result;
  insert into public.billing(order_id, checkout_input) values (result.id, request_snapshot);
  insert into public.order_items(order_id, line_no, menu_item_id, name, unit_cents, quantity, removed_ingredients)
    select result.id, (v->>'line')::int, (v->>'item')::uuid, v->>'name', (v->>'unit')::int,
      (v->>'quantity')::int, array(select jsonb_array_elements_text(v->'removed'))
    from jsonb_array_elements(normalized) as x(v);
  return result;
end $$;

create function public.foodie_attach_payment(order_uuid uuid, intent text) returns boolean
language sql security definer set search_path = '' as $$
  with changed as (
    update public.billing b set payment_intent_id = intent
    where b.order_id = order_uuid and (b.payment_intent_id is null or b.payment_intent_id = intent)
    returning 1
  ) select exists (select 1 from changed)
$$;

create function public.foodie_confirm_payment(order_uuid uuid, intent text, received integer, currency_code text)
returns boolean language plpgsql security definer set search_path = '' as $$
declare result public.orders;
begin
  select o.* into result from public.orders o join public.billing b on b.order_id = o.id
    where o.id = order_uuid and b.payment_intent_id = intent for update of o;
  if not found or result.total_cents <> received or result.currency <> currency_code then return false; end if;
  if result.status is null then
    update public.orders set status = 'placed', payment_state = 'paid' where id = result.id;
  end if;
  return true;
end $$;

create function public.foodie_next_status(
  order_uuid uuid, expected public.order_status, next_status public.order_status, arrival_minutes integer default null
) returns public.orders language plpgsql security definer set search_path = '' as $$
declare
  result public.orders;
  actor uuid := auth.uid();
  is_staff boolean;
  can_cancel boolean;
  next_eta timestamptz;
begin
  if actor is null then raise exception 'Sign in required' using errcode = '42501'; end if;
  select * into result from public.orders where id = order_uuid for update;
  if not found then raise exception 'Order unavailable' using errcode = '42501'; end if;
  is_staff := exists (select 1 from public.restaurant_members m
    where m.restaurant_id = result.restaurant_id and m.user_id = actor);
  can_cancel := result.customer_id = actor and next_status = 'canceled';
  if not (is_staff or coalesce(can_cancel, false)) then
    raise exception 'Order unavailable' using errcode = '42501';
  end if;
  if result.status is null or expected is null or next_status is null then
    raise exception 'A paid order and valid statuses are required' using errcode = '22023';
  end if;
  if result.status = next_status and expected <> next_status then return result; end if;
  if result.status <> expected then raise exception 'Order status changed. Refresh and retry' using errcode = '40001'; end if;

  if next_status = 'canceled' then
    if not can_cancel or expected not in ('placed', 'accepted') then
      raise exception 'Customer cancellation is unavailable' using errcode = '42501';
    end if;
  elsif not is_staff or not (
    (expected = 'placed' and next_status in ('accepted','rejected'))
    or (expected = 'accepted' and next_status = 'preparing')
    or (expected = 'preparing' and next_status = 'ready')
    or (expected = 'ready' and next_status = 'waiting_for_delivery_person')
    or (expected = 'waiting_for_delivery_person' and next_status = 'out_for_delivery')
    or (expected = 'out_for_delivery' and next_status = 'delivered')
  ) then raise exception 'Invalid status transition' using errcode = '22023';
  end if;

  if arrival_minutes is not null then
    if next_status <> 'out_for_delivery' or arrival_minutes not between 1 and 120 then
      raise exception 'Invalid delivery estimate' using errcode = '22023';
    end if;
    next_eta := clock_timestamp() + make_interval(mins => arrival_minutes);
  end if;
  update public.orders set status = next_status, eta_at = next_eta,
    payment_state = case when next_status in ('rejected','canceled') then 'refund_pending'::public.payment_state else payment_state end
    where id = order_uuid returning * into result;
  return result;
end $$;

create function public.foodie_enqueue_status() returns trigger
language plpgsql security definer set search_path = '' as $$
declare event_id bigint;
begin
  if new.status is null or (tg_op = 'UPDATE' and old.status is not distinct from new.status) then return new; end if;
  insert into public.order_events(order_id, status, eta_at) values (new.id, new.status, new.eta_at) returning id into event_id;
  insert into public.delivery_jobs(event_id, channel, device_id, job_key)
    select event_id, 'push', d.id, event_id || ':push:' || d.id
    from public.push_devices d where d.user_id = new.customer_id and d.enabled;
  insert into public.delivery_jobs(event_id, channel, device_id, job_key)
    select event_id, 'live', d.id, event_id || ':live:' || d.id || ':' || a.activity_token
    from public.live_activities a join public.push_devices d on d.id = a.device_id
    where a.order_id = new.id and d.user_id = new.customer_id and d.enabled and d.platform = 'ios';
  if new.status in ('rejected','canceled') then
    insert into public.delivery_jobs(event_id, channel, job_key) values (event_id, 'refund', 'refund:' || new.id);
  end if;
  return new;
end $$;
create trigger foodie_order_status after insert or update of status on public.orders
  for each row execute function public.foodie_enqueue_status();

create function public.foodie_register_device(installation uuid, device_platform text, fcm_token text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  actor uuid := auth.uid();
  device public.push_devices;
begin
  if actor is null then raise exception 'Sign in required' using errcode = '42501'; end if;
  if installation is null or device_platform is null or device_platform not in ('ios','android')
    or fcm_token is null or length(fcm_token) not between 20 and 4096 then
    raise exception 'Invalid push registration' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('device-token:' || fcm_token, 0));
  select * into device from public.push_devices d where d.token = fcm_token for update;
  if found and (device.user_id <> actor or device.installation_id <> installation) then
    if device.user_id <> actor and device.installation_id <> installation then
      raise exception 'Push token belongs to another installation' using errcode = '42501';
    end if;
    delete from public.push_devices where id = device.id;
  end if;
  insert into public.push_devices(user_id, installation_id, platform, token)
    values (actor, installation, device_platform, fcm_token)
    on conflict (user_id, installation_id) do update set
      token = excluded.token, platform = excluded.platform, enabled = true, updated_at = clock_timestamp()
    returning * into device;
  if device.platform <> 'ios' then delete from public.live_activities where device_id = device.id; end if;
  return device.id;
end $$;

create function public.foodie_unregister_device(installation uuid)
returns void language sql security definer set search_path = '' as $$
  delete from public.push_devices where user_id = auth.uid() and installation_id = installation
$$;

create function public.foodie_register_activity(order_uuid uuid, installation uuid, push_token text)
returns void language plpgsql security definer set search_path = '' as $$
declare
  device public.push_devices;
  order_row public.orders;
  latest_event bigint;
  normalized text := lower(push_token);
begin
  if auth.uid() is null or normalized is null or length(normalized) not between 32 and 512 or normalized !~ '^[0-9a-f]+$' then
    raise exception 'Invalid activity registration' using errcode = '22023';
  end if;
  select * into order_row from public.orders o where o.id = order_uuid and o.customer_id = auth.uid() for share;
  if not found or order_row.status is null then raise exception 'Order unavailable' using errcode = '42501'; end if;
  select * into device from public.push_devices d
    where d.user_id = auth.uid() and d.installation_id = installation and d.platform = 'ios' and d.enabled for share;
  if not found then raise exception 'Register an iOS push device first' using errcode = '42501'; end if;
  insert into public.live_activities(order_id, device_id, activity_token) values (order_uuid, device.id, normalized)
    on conflict (order_id, device_id) do update set activity_token = excluded.activity_token;
  select e.id into latest_event from public.order_events e where e.order_id = order_uuid order by e.id desc limit 1;
  if latest_event is not null then
    insert into public.delivery_jobs(event_id, channel, device_id, job_key)
      values (latest_event, 'live', device.id, latest_event || ':live:' || device.id || ':' || normalized)
      on conflict (job_key) do nothing;
  end if;
end $$;

create function public.foodie_claim_jobs(batch_size integer default 8)
returns table (
  job_id bigint, lease_id uuid, kind text, attempt integer, event_id bigint, order_id uuid,
  status public.order_status, eta_at timestamptz, latest boolean, device_id uuid,
  fcm_token text, activity_token text, payment_intent_id text, refund_id text, amount_cents integer
)
language sql security definer set search_path = '' as $$
  with picked as (
    select j.id from public.delivery_jobs j
    where j.finished_at is null and j.next_run_at <= now() and (j.lease_until is null or j.lease_until < now())
    order by j.next_run_at, j.id
    limit least(greatest(coalesce(batch_size, 8), 1), 20)
    for update skip locked
  ), taken as (
    update public.delivery_jobs j set attempts = j.attempts + 1,
      lease_until = now() + interval '4 minutes', lease_token = gen_random_uuid()
    from picked p where j.id = p.id returning j.*
  ) select j.id, j.lease_token, j.channel, j.attempts, e.id, o.id, e.status, e.eta_at,
    not exists (select 1 from public.order_events recent where recent.order_id = o.id and recent.id > e.id),
    d.id, d.token,
    case when d.platform = 'ios' and j.job_key = e.id || ':live:' || d.id || ':' || a.activity_token
      then a.activity_token end,
    b.payment_intent_id, b.refund_id, o.total_cents
  from taken j
  join public.order_events e on e.id = j.event_id
  join public.orders o on o.id = e.order_id
  left join public.billing b on b.order_id = o.id
  left join public.push_devices d on d.id = j.device_id and d.enabled and d.user_id = o.customer_id
  left join public.live_activities a on a.order_id = o.id and a.device_id = d.id
$$;

create function public.foodie_finish_job(job bigint, lease uuid, outcome text, detail text default null)
returns boolean language sql security definer set search_path = '' as $$
  with finished as (
    update public.delivery_jobs j set
      finished_at = case when outcome = 'retry' and j.attempts < 12 then null else clock_timestamp() end,
      next_run_at = clock_timestamp() + make_interval(secs => least(3600, (15 * power(2, least(8, j.attempts)))::int)),
      last_error = case when outcome = 'ok' then null else left(coalesce(detail, outcome), 240) end,
      lease_until = null, lease_token = null
    where j.id = job and j.lease_token = lease and j.finished_at is null and outcome in ('ok','retry','failed')
    returning 1
  ) select exists (select 1 from finished)
$$;

create function public.foodie_store_refund(order_uuid uuid, intent text, refund text, amount integer, succeeded boolean)
returns boolean language plpgsql security definer set search_path = '' as $$
declare result public.orders;
begin
  select o.* into result from public.orders o join public.billing b on b.order_id = o.id
    where o.id = order_uuid and b.payment_intent_id = intent for update of o;
  if not found or result.total_cents <> amount or result.payment_state not in ('refund_pending','refunded') then return false; end if;
  update public.billing b set refund_id = refund where b.order_id = order_uuid and (b.refund_id is null or b.refund_id = refund);
  if not found then return false; end if;
  if succeeded and result.payment_state = 'refund_pending' then
    update public.orders set payment_state = 'refunded' where id = order_uuid;
  end if;
  return true;
end $$;

revoke all on function public.foodie_create_checkout(uuid, uuid, uuid, jsonb, text, text, text, boolean, smallint),
  public.foodie_attach_payment(uuid, text), public.foodie_confirm_payment(uuid, text, integer, text),
  public.foodie_next_status(uuid, public.order_status, public.order_status, integer),
  public.foodie_enqueue_status(), public.foodie_register_device(uuid, text, text),
  public.foodie_unregister_device(uuid), public.foodie_register_activity(uuid, uuid, text),
  public.foodie_claim_jobs(integer), public.foodie_finish_job(bigint, uuid, text, text),
  public.foodie_store_refund(uuid, text, text, integer, boolean) from public, anon, authenticated;
grant execute on function public.foodie_create_checkout(uuid, uuid, uuid, jsonb, text, text, text, boolean, smallint),
  public.foodie_attach_payment(uuid, text), public.foodie_confirm_payment(uuid, text, integer, text),
  public.foodie_claim_jobs(integer), public.foodie_finish_job(bigint, uuid, text, text),
  public.foodie_store_refund(uuid, text, text, integer, boolean) to service_role;
grant execute on function public.foodie_next_status(uuid, public.order_status, public.order_status, integer),
  public.foodie_register_device(uuid, text, text), public.foodie_unregister_device(uuid),
  public.foodie_register_activity(uuid, uuid, text) to authenticated;

alter publication supabase_realtime add table public.orders, public.order_events;

commit;
