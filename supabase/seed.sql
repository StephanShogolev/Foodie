insert into public.restaurants (id, name, cuisine, address, latitude, longitude, delivery_minutes, delivery_fee_cents)
values ('7c819d92-ea01-4405-a404-c502de590aa1', 'Basil Kitchen', 'Italian', '24 Market Street', null, null, 30, 399)
on conflict (id) do nothing;

insert into public.menu_items (id, restaurant_id, name, category, price_cents, description, weight_grams, calories, removable_ingredients)
values
  ('74247270-b515-493f-b0b7-dc9af21f1351','7c819d92-ea01-4405-a404-c502de590aa1','Burrata pesto pasta','Mains',1400,'Basil pesto, burrata and roasted cherry tomatoes.',320,620,array['Cherry tomatoes','Pine nuts','Fresh basil']),
  ('74247270-b515-493f-b0b7-dc9af21f1352','7c819d92-ea01-4405-a404-c502de590aa1','Lemon herb salad','Sides',900,'Herbs, seasonal greens and lemon dressing.',240,310,'{}'),
  ('74247270-b515-493f-b0b7-dc9af21f1353','7c819d92-ea01-4405-a404-c502de590aa1','Rosemary focaccia','Sides',300,'House focaccia with rosemary.',100,260,'{}')
on conflict (id) do nothing;

update public.restaurants set image_url = 'assets/design/376513742b453c1b.png'
where id = '7c819d92-ea01-4405-a404-c502de590aa1' and image_url is null;

update public.menu_items m set image_url = images.path
from (values
  ('74247270-b515-493f-b0b7-dc9af21f1351'::uuid, 'assets/design/376513742b453c1b.png'),
  ('74247270-b515-493f-b0b7-dc9af21f1352'::uuid, 'assets/design/f7999a914da15d16.png'),
  ('74247270-b515-493f-b0b7-dc9af21f1353'::uuid, 'assets/design/dcadc09158028a35.png')
) as images(id, path)
where m.id = images.id and m.image_url is null;
