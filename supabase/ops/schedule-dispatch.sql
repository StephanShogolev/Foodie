-- Run once as the database administrator after creating both Vault secrets.
create extension if not exists pg_cron;
create extension if not exists pg_net;

do $$
begin
  if (select count(distinct name) from vault.decrypted_secrets
    where name in ('foodie_project_url','foodie_dispatch_secret') and length(decrypted_secret) > 0) <> 2 then
    raise exception 'Set foodie_project_url and foodie_dispatch_secret in Vault first';
  end if;
end $$;

select cron.schedule('foodie-dispatch', '* * * * *', $dispatch$
  select net.http_post(
    url := rtrim((select decrypted_secret from vault.decrypted_secrets where name = 'foodie_project_url'), '/') || '/functions/v1/dispatch',
    headers := jsonb_build_object(
      'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'foodie_dispatch_secret'),
      'Content-Type', 'application/json'
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 55000
  )
$dispatch$);
