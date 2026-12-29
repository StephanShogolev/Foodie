begin;
insert into auth.users(id, email) values
 ('c0000000-0000-4000-8000-000000000001','foodie-customer@example.test'),
 ('c0000000-0000-4000-8000-000000000002','foodie-restaurant@example.test'),
 ('c0000000-0000-4000-8000-000000000003','foodie-outsider@example.test');

insert into public.restaurant_members values
 ('7c819d92-ea01-4405-a404-c502de590aa1', 'c0000000-0000-4000-8000-000000000002');

set local role authenticated;
set local "request.jwt.claim.sub" = 'c0000000-0000-4000-8000-000000000001';
select public.foodie_register_device('c0000000-0000-4000-8000-000000000011', 'ios', 'ios-registration-token-example');
select public.foodie_register_device('c0000000-0000-4000-8000-000000000012', 'android', 'android-registration-token-example');
do $$
begin
  begin
    insert into public.restaurant_members values ('7c819d92-ea01-4405-a404-c502de590aa1', auth.uid());
    raise exception 'Customer self-assigned restaurant access';
  exception when insufficient_privilege then null;
  end;
end $$;

reset role;
create temporary table test_orders (key integer primary key, id uuid not null);
grant select on test_orders to authenticated;

do $$
declare
  row_result public.orders;
  duplicate_order public.orders;
  fixture jsonb := '[{"menuItemId":"74247270-b515-493f-b0b7-dc9af21f1351","quantity":2,"removedIngredients":["Pine nuts"],"price":1}]';
  customer uuid := 'c0000000-0000-4000-8000-000000000001';
  venue uuid := '7c819d92-ea01-4405-a404-c502de590aa1';
  request_key uuid;
begin
  for i in 1..3 loop
    request_key := ('c0000000-0000-4000-8000-00000000002' || i)::uuid;
    row_result := public.foodie_create_checkout(customer, request_key, venue, fixture, '12 Test Street', '', '', false, 0::smallint);
    assert row_result.total_cents = 3199 and row_result.status is null, 'Server pricing and draft state';
    insert into test_orders values (i, row_result.id);
    duplicate_order := public.foodie_create_checkout(customer, request_key, venue, fixture, '12 Test Street', '', '', false, 0::smallint);
    assert duplicate_order.id = row_result.id, 'Checkout deduplicates retries';
    assert public.foodie_attach_payment(row_result.id, 'pi_test_' || i), 'Payment binding';
    assert not public.foodie_attach_payment(row_result.id, 'pi_wrong'), 'Cannot replace bound intent';
    assert not public.foodie_confirm_payment(row_result.id, 'pi_test_' || i, 1, 'usd'), 'Reject incorrect amount';
    assert public.foodie_confirm_payment(row_result.id, 'pi_test_' || i, 3199, 'usd'), 'Record paid order';
    assert public.foodie_confirm_payment(row_result.id, 'pi_test_' || i, 3199, 'usd'), 'Webhook retry is idempotent';
  end loop;
  assert (select count(*) from public.order_events) = 3, 'One placed event per order';
end $$;

set local role authenticated;
set local "request.jwt.claim.sub" = 'c0000000-0000-4000-8000-000000000003';
do $$
declare order_id uuid := (select id from test_orders where key = 1);
begin
  assert (select count(*) from public.orders) = 0, 'Outsider cannot read an order';
  assert (select count(*) from public.order_items) = 0, 'Outsider cannot read order items';
  begin
    perform public.foodie_next_status(order_id, 'placed', 'accepted');
    raise exception 'Outsider advanced order';
  exception when insufficient_privilege then null;
  end;
  begin
    perform 1 from public.push_devices;
    raise exception 'Outsider read a push token';
  exception when insufficient_privilege then null;
  end;
end $$;

set local "request.jwt.claim.sub" = 'c0000000-0000-4000-8000-000000000001';
do $$
declare order_id uuid := (select id from test_orders where key = 1);
begin
  begin
    perform public.foodie_register_activity(order_id, 'c0000000-0000-4000-8000-000000000012', repeat('a',64));
    raise exception 'Android registered a Live Activity';
  exception when insufficient_privilege then null;
  end;
  perform public.foodie_register_activity(order_id, 'c0000000-0000-4000-8000-000000000011', repeat('a',64));
  perform public.foodie_next_status((select id from test_orders where key = 3), 'placed', 'canceled');
end $$;

set local "request.jwt.claim.sub" = 'c0000000-0000-4000-8000-000000000002';
do $$
declare order_id uuid := (select id from test_orders where key = 1);
begin
  assert (select count(*) from public.orders) = 3, 'Mapped restaurant can see its paid orders';
  begin
    perform public.foodie_next_status(order_id, 'placed', 'preparing');
    raise exception 'Restaurant skipped a state';
  exception when invalid_parameter_value then null;
  end;
  perform public.foodie_next_status(order_id, 'placed', 'accepted');
  perform public.foodie_next_status(order_id, 'placed', 'accepted');
  perform public.foodie_next_status(order_id, 'accepted', 'preparing');
  perform public.foodie_next_status(order_id, 'preparing', 'ready');
  perform public.foodie_next_status(order_id, 'ready', 'waiting_for_delivery_person');
  perform public.foodie_next_status(order_id, 'waiting_for_delivery_person', 'out_for_delivery', 12);
  perform public.foodie_next_status(order_id, 'out_for_delivery', 'delivered');
  perform public.foodie_next_status((select id from test_orders where key = 2), 'placed', 'rejected');
end $$;

reset role;
do $$
declare
  count_claims integer;
  sample_job record;
begin
  assert (select count(distinct status) from public.order_events) = 9, 'All nine statuses recorded';
  assert (select count(*) from public.order_events) = 11, 'No duplicate status on retry';
  assert (select count(*) from public.delivery_jobs where channel = 'push') = 22, 'Push event enqueued per registered device and status';
  assert (select count(*) from public.delivery_jobs where channel = 'live') = 7, 'Live Activity receives seven events on iOS only';
  assert (select count(*) from public.delivery_jobs where channel = 'refund') = 2, 'Cancelled and rejected orders get refund jobs';
  assert (select count(*) from public.orders where payment_state = 'refund_pending') = 2, 'Both refunds are pending until Stripe confirms';
  select count(*) into count_claims from public.foodie_claim_jobs(20);
  assert count_claims = 20, 'First worker can claim up to twenty jobs';
  select * into sample_job from public.foodie_claim_jobs(1);
  assert found, 'A second worker can claim an unleased job';
  assert not public.foodie_finish_job(sample_job.job_id, gen_random_uuid(), 'ok'), 'A wrong lease cannot acknowledge work';
  assert public.foodie_finish_job(sample_job.job_id, sample_job.lease_id, 'ok'), 'A valid lease acknowledges work';
  update public.delivery_jobs j set attempts = 12, lease_token = gen_random_uuid()
  where j.channel = 'refund'
    and j.event_id = (select id from public.order_events where status = 'canceled')
  returning j.id as job_id, j.lease_token as lease_id into sample_job;
  assert public.foodie_finish_job(sample_job.job_id, sample_job.lease_id, 'retry', 'Waiting for Stripe refund');
  assert (select finished_at is null and next_run_at > now() from public.delivery_jobs where id = sample_job.job_id),
    'Refund retries continue after the delivery attempt limit';
  update public.delivery_jobs set lease_token = gen_random_uuid() where id = sample_job.job_id
  returning id as job_id, lease_token as lease_id into sample_job;
  assert public.foodie_finish_job(sample_job.job_id, sample_job.lease_id, 'failed', 'Stripe refund failed');
  assert (select refund_needs_attention from public.orders where id = (select id from test_orders where key = 3)),
    'Terminal Stripe refunds are visible for follow-up';
  assert public.foodie_store_refund((select id from test_orders where key = 2), 'pi_test_2', 're_test_2', 3199, true);
  assert (select payment_state from public.orders where id = (select id from test_orders where key = 2)) = 'refunded';
end $$;
set local role authenticated;
set local "request.jwt.claim.sub" = 'c0000000-0000-4000-8000-000000000003';
do $$
begin
  begin
    perform public.foodie_update_menu_exclusions('7c819d92-ea01-4405-a404-c502de590aa1', '74247270-b515-493f-b0b7-dc9af21f1351', array['Basil']);
    raise exception 'Outsider changed the restaurant menu';
  exception when insufficient_privilege then null;
  end;
end $$;

set local "request.jwt.claim.sub" = 'c0000000-0000-4000-8000-000000000002';
select public.foodie_update_menu_exclusions('7c819d92-ea01-4405-a404-c502de590aa1', '74247270-b515-493f-b0b7-dc9af21f1351', array[' Fresh basil ', 'Fresh basil', 'Pine nuts']);
do $$
begin
  assert (select removable_ingredients = array['Fresh basil', 'Pine nuts']
    from public.menu_items where id = '74247270-b515-493f-b0b7-dc9af21f1351'),
    'Restaurant can save and normalize menu exclusions';
end $$;
reset role;
rollback;
