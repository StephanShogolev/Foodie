alter table public.restaurants add column image_url text;
alter table public.orders add column refund_needs_attention boolean not null default false;

create or replace function public.foodie_finish_job(job bigint, lease uuid, outcome text, detail text default null)
returns boolean language sql security definer set search_path = '' as $$
  with finished as (
    update public.delivery_jobs j set
      finished_at = case
        when outcome = 'retry' and (j.channel = 'refund' or j.attempts < 12)
          then null
        else clock_timestamp()
      end,
      next_run_at = clock_timestamp() + make_interval(secs => least(3600, (15 * power(2, least(8, j.attempts)))::int)),
      last_error = case when outcome = 'ok' then null else left(coalesce(detail, outcome), 240) end,
      lease_until = null, lease_token = null
    where j.id = job and j.lease_token = lease and j.finished_at is null and outcome in ('ok','retry','failed')
    returning j.event_id, j.channel
  ), flagged as (
    update public.orders o set refund_needs_attention = true
    from finished f join public.order_events e on e.id = f.event_id
    where f.channel = 'refund' and outcome = 'failed' and e.order_id = o.id
      and o.payment_state = 'refund_pending'
  ) select exists (select 1 from finished)
$$;

-- Recover retryable jobs that the previous delivery limit had stopped.
update public.delivery_jobs j set finished_at = null, next_run_at = now()
from public.order_events e join public.orders o on o.id = e.order_id
where j.event_id = e.id and j.channel = 'refund'
  and o.payment_state = 'refund_pending' and j.finished_at is not null and j.attempts >= 12
  and j.last_error in ('No payment intent attached', 'Could not record Stripe refund',
    'Waiting for Stripe refund', 'refund provider request failed', 'retry');

update public.orders o set refund_needs_attention = true
from public.order_events e join public.delivery_jobs j on j.event_id = e.id
where o.id = e.order_id and o.payment_state = 'refund_pending'
  and j.channel = 'refund' and j.finished_at is not null and j.last_error is not null;

update public.restaurants set image_url = 'assets/design/376513742b453c1b.png'
where id = '7c819d92-ea01-4405-a404-c502de590aa1' and image_url is null;

update public.menu_items m set image_url = images.path
from (values
  ('74247270-b515-493f-b0b7-dc9af21f1351'::uuid, 'assets/design/376513742b453c1b.png'),
  ('74247270-b515-493f-b0b7-dc9af21f1352'::uuid, 'assets/design/f7999a914da15d16.png'),
  ('74247270-b515-493f-b0b7-dc9af21f1353'::uuid, 'assets/design/dcadc09158028a35.png')
) as images(id, path)
where m.id = images.id and m.image_url is null;
