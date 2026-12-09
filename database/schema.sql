-- =====================================================================
-- Eli's Baking · Base de datos (Supabase / PostgreSQL)
--
-- Cómo usarlo: Supabase → SQL Editor → New query → pega TODO este
-- archivo → Run. Después haz lo mismo con seed.sql.
-- Se puede volver a ejecutar sin perder datos ni duplicar nada.
--
-- Tablas: products, product_presentations, coupons, delivery_zones,
--         settings, orders, order_items, order_history
--
-- Seguridad (RLS):
--   · Visitantes (anon): solo LEEN el catálogo, las zonas y los ajustes,
--     y crean pedidos ÚNICAMENTE con la función create_order().
--     No pueden ver pedidos ni cupones.
--   · Usuario con sesión iniciada (authenticated): acceso total. Por eso
--     hay que desactivar el registro público ("Allow new users to sign up")
--     y crear a mano solo el usuario del panel. Ver README.md.
--
-- Si antes ejecutaste la versión anterior (tablas en español: productos,
-- pedidos, ...), ya no se usan. Puedes borrarlas con:
--   drop table if exists pedido_historial, pedido_items, pedidos, opciones_producto,
--     presentaciones, productos, categorias, cupones, zonas_entrega, ajustes,
--     administradores cascade;
-- =====================================================================

-- ---------- Catálogo ----------
create table if not exists products (
  id           text primary key,                       -- 'mini', 'cupcakes', ...
  category     text not null,                          -- 'Pasteles', 'Cupcakes', ...
  name         text not null,
  badge        text,                                   -- subtítulo del producto
  tag          text,                                   -- etiqueta: 'Más pedido', 'Nuevo'...
  description  text,
  image_url    text,
  stock        int  not null default 0 check (stock >= 0),
  min_days     int  not null default 2 check (min_days >= 0),   -- días mínimos de anticipación
  quote        boolean not null default false,         -- se cotiza por WhatsApp (sin precio fijo)
  flavors      text[] not null default '{}',           -- sabores disponibles
  decorations  text[] not null default '{}',           -- decoraciones disponibles
  active       boolean not null default true,
  sort         int  not null default 0,
  created_at   timestamptz not null default now()
);

create table if not exists product_presentations (
  id          bigserial primary key,
  product_id  text not null references products(id) on delete cascade,
  label       text not null,                           -- 'Box de 6'
  price       numeric(10,2) not null check (price >= 0),
  promo_qty   int check (promo_qty is null or promo_qty >= 2),             -- promoción "N por L. X": N
  promo_price numeric(10,2) check (promo_price is null or promo_price >= 0), -- ... y X
  sort        int not null default 0,
  unique (product_id, label)
);

-- ---------- Cupones, zonas y ajustes ----------
create table if not exists coupons (
  code         text primary key check (code = upper(code)),   -- 'ELINAVIDAD'
  type         text not null check (type in ('pct','fixed','ship')),  -- %, monto fijo, envío gratis
  value        numeric(10,2) not null default 0 check (value >= 0),
  min_purchase numeric(10,2) not null default 0,
  label        text,
  valid_text   text,                                   -- texto mostrado: '1 – 24 dic'
  valid_from   date,
  valid_to     date,
  active       boolean not null default true
);

create table if not exists delivery_zones (
  id      serial primary key,
  name    text not null unique,
  cost    numeric(10,2) not null check (cost >= 0),
  sort    int not null default 0,
  active  boolean not null default true
);

-- deposit_pct, deposit_min, flavor_surcharges, order_prefix, business
create table if not exists settings (
  key    text primary key,
  value  jsonb not null
);

-- ---------- Pedidos ----------
create table if not exists orders (
  id               text primary key,                   -- 'ELI-1209-4821'
  created_at       timestamptz not null default now(),
  status           text not null default 'nuevo'
                   check (status in ('nuevo','confirmado','preparacion','listo','entregado','cancelado')),
  pay_status       text not null default 'pendiente'
                   check (pay_status in ('pendiente','anticipo','pagado')),
  customer_name    text not null,
  customer_phone   text not null,
  delivery_method  text not null check (delivery_method in ('delivery','pickup')),
  zone_id          int references delivery_zones(id) on delete set null,
  zone_name        text,                               -- copia histórica
  address          text,
  reference        text,
  pay_method       text not null check (pay_method in ('card','transfer','cash')),
  pay_details      jsonb,                              -- {brand,last4,auth} | {bank} | {where,cashWith,change}
                                                       -- NUNCA se guarda el número completo de tarjeta ni el CVV
  coupon_code      text references coupons(code) on update cascade on delete set null,
  coupon_snapshot  jsonb,                              -- el cupón tal como estaba al hacer el pedido
  list_total       numeric(10,2) not null default 0,   -- precio de lista
  promo            numeric(10,2) not null default 0,   -- ahorro por promociones
  subtotal         numeric(10,2) not null default 0,
  discount         numeric(10,2) not null default 0,   -- cupón
  shipping         numeric(10,2) not null default 0,
  total            numeric(10,2) not null default 0,
  deposit          numeric(10,2) not null default 0,   -- anticipo requerido
  admin_notes      text,
  demo             boolean not null default false
);
create index if not exists orders_created_idx on orders (created_at desc);
create index if not exists orders_status_idx  on orders (status);

create table if not exists order_items (
  id             bigserial primary key,
  order_id       text not null references orders(id) on delete cascade,
  product_id     text references products(id) on delete set null,
  name           text not null,                        -- copia histórica
  presentation   text,
  flavor         text,
  decoration     text,
  event          text,
  message        text,                                 -- mensaje escrito en el producto
  note           text,                                 -- nota para la pastelera
  delivery_date  date,
  custom         boolean not null default false,       -- hecho en "Personaliza tu pedido"
  quantity       int not null check (quantity > 0),
  unit_price     numeric(10,2) not null,
  total          numeric(10,2) not null
);
create index if not exists order_items_order_idx on order_items (order_id);

create table if not exists order_history (
  id          bigserial primary key,
  order_id    text not null references orders(id) on delete cascade,
  event       text not null,                           -- 'Estado cambiado a «Realizado»'
  created_at  timestamptz not null default now()
);
create index if not exists order_history_order_idx on order_history (order_id);

-- =====================================================================
-- Historial automático: cada cambio de estado o de pago queda registrado
-- con los mismos textos que muestra el panel ("listo" se muestra como
-- "Realizado").
-- =====================================================================
create or replace function log_order_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status then
    insert into order_history (order_id, event) values (new.id,
      case new.status
        when 'cancelado' then 'Pedido cancelado'
        else 'Estado cambiado a «' || case new.status
          when 'nuevo'       then 'Nuevo'
          when 'confirmado'  then 'Confirmado'
          when 'preparacion' then 'En preparación'
          when 'listo'       then 'Realizado'
          when 'entregado'   then 'Entregado'
          else new.status end || '»'
      end);
  end if;
  if new.pay_status is distinct from old.pay_status then
    insert into order_history (order_id, event) values (new.id,
      'Pago: ' || case new.pay_status
        when 'pendiente' then 'pago pendiente'
        when 'anticipo'  then 'anticipo recibido'
        when 'pagado'    then 'pagado'
        else new.pay_status end);
  end if;
  return new;
end $$;

drop trigger if exists trg_order_change on orders;
create trigger trg_order_change after update of status, pay_status on orders
  for each row execute function log_order_change();

-- =====================================================================
-- create_order: la tienda llama a esta función (RPC) para registrar un
-- pedido. El SERVIDOR recalcula todo (precios, recargo por sabor,
-- promociones, cupón, envío y anticipo), revisa y descuenta el stock y
-- genera el N.º de pedido. Así nadie puede mandar precios alterados.
--
-- Ejemplo de p_order:
-- { "customer": {"name":"Ana López","phone":"9999-9999"},
--   "delivery": {"method":"delivery","zone":"Centro de La Ceiba","address":"...","reference":"..."},
--   "payment":  {"method":"cash","details":{"cashWith":1000}},
--   "coupon":   "ELINAVIDAD",
--   "items": [{"product_id":"mini","presentation":"4 a 6 porciones","flavor":"Chocolate",
--              "decoration":"Navideña","message":"Feliz Navidad","note":"",
--              "delivery_date":"2026-12-20","quantity":1,"custom":true}] }
-- =====================================================================
create or replace function create_order(p_order jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_tz      constant text := 'America/Tegucigalpa';
  v_today   date    := (now() at time zone v_tz)::date;
  v_prefix  text    := coalesce((select value #>> '{}' from settings where key = 'order_prefix'), 'ELI');
  v_dep_pct numeric := coalesce((select (value #>> '{}')::numeric from settings where key = 'deposit_pct'), 40);
  v_dep_min numeric := coalesce((select (value #>> '{}')::numeric from settings where key = 'deposit_min'), 3000);
  v_extras  jsonb   := coalesce((select value from settings where key = 'flavor_surcharges'), '{}'::jsonb);

  v_name    text  := btrim(coalesce(p_order #>> '{customer,name}', ''));
  v_phone   text  := btrim(coalesce(p_order #>> '{customer,phone}', ''));
  v_method  text  := p_order #>> '{delivery,method}';
  v_address text  := nullif(btrim(coalesce(p_order #>> '{delivery,address}', '')), '');
  v_pay     text  := p_order #>> '{payment,method}';
  v_det     jsonb := coalesce(p_order #> '{payment,details}', '{}'::jsonb);
  v_items   jsonb := coalesce(p_order -> 'items', '[]'::jsonb);
  v_code    text  := nullif(upper(btrim(coalesce(p_order ->> 'coupon', ''))), '');

  v_item jsonb; v_prod products%rowtype; v_pres product_presentations%rowtype;
  v_zone delivery_zones%rowtype; v_coupon coupons%rowtype;
  v_qty int; v_groups int; v_flavor text; v_decor text; v_date date;
  v_extra numeric; v_unit numeric; v_line numeric; v_cash numeric;
  v_lines jsonb := '[]'::jsonb;
  v_list numeric := 0; v_sub numeric := 0; v_disc numeric := 0; v_ship numeric := 0;
  v_total numeric; v_dep numeric; v_pay_det jsonb; v_id text;
begin
  -- 1. datos del cliente, entrega y pago
  if length(v_name) < 3 then raise exception 'Escribe tu nombre completo.'; end if;
  if length(regexp_replace(v_phone, '\D', '', 'g')) < 8 then raise exception 'El número de WhatsApp debe tener 8 dígitos.'; end if;
  if v_method is null or v_method not in ('delivery','pickup') then raise exception 'Método de entrega no válido.'; end if;
  if v_pay is null or v_pay not in ('card','transfer','cash') then raise exception 'Método de pago no válido.'; end if;
  if jsonb_typeof(v_items) <> 'array' or jsonb_array_length(v_items) = 0 then raise exception 'El pedido no tiene productos.'; end if;
  if jsonb_array_length(v_items) > 30 then raise exception 'Demasiados productos en un solo pedido.'; end if;

  if v_method = 'delivery' then
    if length(coalesce(v_address, '')) < 6 then raise exception 'Escribe la dirección de entrega.'; end if;
    select * into v_zone from delivery_zones where name = p_order #>> '{delivery,zone}' and active;
    if not found then raise exception 'Zona de entrega no válida.'; end if;
    v_ship := v_zone.cost;
  end if;

  -- 2. productos: precio real, sabor, decoración, fecha, stock y promoción
  for v_item in select * from jsonb_array_elements(v_items) loop
    v_qty := coalesce((v_item ->> 'quantity')::int, 0);
    if v_qty < 1 or v_qty > 50 then raise exception 'Cantidad no válida.'; end if;

    select * into v_prod from products where id = v_item ->> 'product_id' and active for update;
    if not found then raise exception 'Producto no disponible: %', coalesce(v_item ->> 'product_id', '?'); end if;
    if v_prod.quote then raise exception '% se cotiza por WhatsApp.', v_prod.name; end if;

    select * into v_pres from product_presentations where product_id = v_prod.id and label = v_item ->> 'presentation';
    if not found then raise exception 'Presentación no válida para %.', v_prod.name; end if;

    v_flavor := nullif(btrim(coalesce(v_item ->> 'flavor', '')), '');
    if cardinality(v_prod.flavors) > 0 then
      if v_flavor is null or not (v_flavor = any (v_prod.flavors)) then raise exception 'Sabor no válido para %.', v_prod.name; end if;
    else
      v_flavor := null;
    end if;
    v_decor := nullif(btrim(coalesce(v_item ->> 'decoration', '')), '');
    if cardinality(v_prod.decorations) > 0 then
      if v_decor is null or not (v_decor = any (v_prod.decorations)) then raise exception 'Decoración no válida para %.', v_prod.name; end if;
    else
      v_decor := null;
    end if;

    v_date := nullif(v_item ->> 'delivery_date', '')::date;
    if v_date is null or v_date < v_today + v_prod.min_days then
      raise exception '% se pide con al menos % días de anticipación.', v_prod.name, v_prod.min_days;
    end if;

    if v_prod.stock < v_qty then
      raise exception 'No hay suficientes existencias de % (quedan %).', v_prod.name, v_prod.stock;
    end if;
    update products set stock = stock - v_qty where id = v_prod.id;

    v_extra := coalesce((v_extras ->> v_flavor)::numeric, 0);
    v_unit  := v_pres.price + v_extra;
    if v_pres.promo_qty is not null and v_pres.promo_price is not null and v_qty >= v_pres.promo_qty then
      v_groups := v_qty / v_pres.promo_qty;
      v_line := v_groups * (v_pres.promo_price + v_extra * v_pres.promo_qty) + (v_qty - v_groups * v_pres.promo_qty) * v_unit;
    else
      v_line := v_unit * v_qty;
    end if;
    v_list := v_list + v_unit * v_qty;
    v_sub  := v_sub + v_line;

    v_lines := v_lines || jsonb_build_object(
      'product_id', v_prod.id, 'name', v_prod.name, 'presentation', v_pres.label,
      'flavor', v_flavor, 'decoration', v_decor,
      'message', left(nullif(btrim(coalesce(v_item ->> 'message', '')), ''), 60),
      'note',    left(nullif(btrim(coalesce(v_item ->> 'note', '')), ''), 140),
      'delivery_date', v_date, 'custom', coalesce((v_item ->> 'custom')::boolean, false),
      'quantity', v_qty, 'unit_price', v_unit, 'total', v_line);
  end loop;

  -- 3. cupón (fechas de validez y compra mínima, en hora de Honduras)
  if v_code is not null then
    select * into v_coupon from coupons where code = v_code and active;
    if not found then raise exception 'Cupón no válido.'; end if;
    if v_coupon.valid_from is not null and v_today < v_coupon.valid_from then raise exception 'El cupón % todavía no está vigente.', v_code; end if;
    if v_coupon.valid_to   is not null and v_today > v_coupon.valid_to   then raise exception 'El cupón % ya venció.', v_code; end if;
    if v_sub < v_coupon.min_purchase then raise exception 'El cupón % requiere una compra mínima de L. %.', v_code, v_coupon.min_purchase; end if;
    v_disc := case v_coupon.type
                when 'pct'  then round(v_sub * v_coupon.value / 100)
                when 'ship' then v_ship
                else least(v_coupon.value, v_sub) end;
  end if;

  -- 4. total y anticipo (solo si el total llega al mínimo)
  v_total := greatest(0, v_sub - v_disc + v_ship);
  v_dep   := case when v_total >= v_dep_min then round(v_total * v_dep_pct / 100) else 0 end;

  -- 5. datos de pago: solo campos seguros (nunca número completo ni CVV)
  if v_pay = 'card' then
    v_pay_det := jsonb_build_object('brand', left(v_det ->> 'brand', 20),
                                    'last4', right(regexp_replace(coalesce(v_det ->> 'last4', ''), '\D', '', 'g'), 4),
                                    'auth',  left(v_det ->> 'auth', 12));
  elsif v_pay = 'transfer' then
    v_pay_det := jsonb_build_object('bank', left(v_det ->> 'bank', 40));
  else
    v_cash := coalesce(nullif(regexp_replace(coalesce(v_det ->> 'cashWith', ''), '\D', '', 'g'), '')::numeric, v_total);
    if v_cash < v_total then raise exception 'El monto en efectivo (L. %) es menor que el total (L. %).', v_cash, v_total; end if;
    v_pay_det := jsonb_build_object('where', case when v_method = 'delivery' then 'entrega' else 'local' end,
                                    'cashWith', v_cash, 'change', v_cash - v_total);
  end if;

  -- 6. N.º de pedido: ELI-MMDD-1234 (único)
  loop
    v_id := v_prefix || '-' || to_char(now() at time zone v_tz, 'MMDD') || '-' || (1000 + floor(random() * 9000))::int;
    exit when not exists (select 1 from orders where id = v_id);
  end loop;

  insert into orders (id, customer_name, customer_phone, delivery_method, zone_id, zone_name, address, reference,
                      pay_method, pay_details, pay_status, coupon_code, coupon_snapshot,
                      list_total, promo, subtotal, discount, shipping, total, deposit)
  values (v_id, left(v_name, 80), left(v_phone, 20), v_method, v_zone.id, v_zone.name,
          case when v_method = 'delivery' then left(v_address, 200) end,
          case when v_method = 'delivery' then left(nullif(btrim(coalesce(p_order #>> '{delivery,reference}', '')), ''), 200) end,
          v_pay, v_pay_det, case when v_pay = 'card' then 'pagado' else 'pendiente' end,
          case when v_code is not null then v_coupon.code end,
          case when v_code is not null then jsonb_build_object('label', v_coupon.label, 'type', v_coupon.type,
                                                               'value', v_coupon.value, 'valid_text', v_coupon.valid_text) end,
          v_list, v_list - v_sub, v_sub, v_disc, v_ship, v_total, v_dep);

  insert into order_items (order_id, product_id, name, presentation, flavor, decoration, message, note,
                           delivery_date, custom, quantity, unit_price, total)
  select v_id, l ->> 'product_id', l ->> 'name', l ->> 'presentation', l ->> 'flavor', l ->> 'decoration',
         l ->> 'message', l ->> 'note', (l ->> 'delivery_date')::date, (l ->> 'custom')::boolean,
         (l ->> 'quantity')::int, (l ->> 'unit_price')::numeric, (l ->> 'total')::numeric
  from jsonb_array_elements(v_lines) l;

  insert into order_history (order_id, event) values (v_id, 'Pedido recibido desde la tienda en línea');
  if v_pay = 'card' then
    insert into order_history (order_id, event) values (v_id, 'Pago con tarjeta aprobado por la pasarela');
  end if;

  return jsonb_build_object('id', v_id, 'list_total', v_list, 'promo', v_list - v_sub, 'subtotal', v_sub,
                            'discount', v_disc, 'shipping', v_ship, 'total', v_total, 'deposit', v_dep);
end $$;

-- =====================================================================
-- Seguridad: Row Level Security (RLS)
-- =====================================================================
alter table products              enable row level security;
alter table product_presentations enable row level security;
alter table coupons               enable row level security;
alter table delivery_zones        enable row level security;
alter table settings              enable row level security;
alter table orders                enable row level security;
alter table order_items           enable row level security;
alter table order_history         enable row level security;

-- Visitantes: solo leen el catálogo activo, las zonas activas y los ajustes.
-- (Los cupones NO son públicos: los revisa create_order en el servidor.)
drop policy if exists "public read" on products;
create policy "public read" on products for select to anon using (active);
drop policy if exists "public read" on product_presentations;
create policy "public read" on product_presentations for select to anon
  using (exists (select 1 from products p where p.id = product_id and p.active));
drop policy if exists "public read" on delivery_zones;
create policy "public read" on delivery_zones for select to anon using (active);
drop policy if exists "public read" on settings;
create policy "public read" on settings for select to anon using (true);

-- Usuario con sesión iniciada (el panel): acceso total a todas las tablas.
do $$
declare t text;
begin
  foreach t in array array['products','product_presentations','coupons','delivery_zones','settings',
                           'orders','order_items','order_history']
  loop
    execute format('drop policy if exists "staff all" on %I', t);
    execute format('create policy "staff all" on %I for all to authenticated using (true) with check (true)', t);
  end loop;
end $$;

-- =====================================================================
-- Permisos (GRANT) explícitos: los proyectos nuevos de Supabase ya no
-- los dan solos. RLS decide QUÉ filas; GRANT decide si se puede tocar
-- la tabla.
-- =====================================================================
grant usage on schema public to anon, authenticated;

revoke all on products, product_presentations, coupons, delivery_zones, settings,
              orders, order_items, order_history from anon;
grant select on products, product_presentations, delivery_zones, settings to anon;

grant select, insert, update, delete on products, product_presentations, coupons, delivery_zones, settings,
                                        orders, order_items, order_history to authenticated;
grant usage, select on all sequences in schema public to authenticated;

revoke all on function create_order(jsonb) from public;
grant execute on function create_order(jsonb) to anon, authenticated;
