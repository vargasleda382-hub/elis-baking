-- =====================================================================
-- Eli's Baking · Base de datos (PostgreSQL / Supabase)
-- Reemplaza lo que hoy se guarda en localStorage (stock, pedidos,
-- cupones, zonas) por tablas compartidas entre la tienda y el panel.
-- Ejecutar en Supabase: SQL Editor -> pegar este archivo -> Run.
-- Luego ejecutar seed.sql para cargar el catálogo.
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------- Catálogo ----------
create table if not exists categorias (
  nombre  text primary key,
  orden   int  not null default 0
);

create table if not exists productos (
  id           text primary key,                 -- 'mini', 'cupcakes', ...
  categoria    text not null references categorias(nombre) on update cascade,
  nombre       text not null,
  insignia     text,                             -- badge
  descripcion  text,
  imagen_url   text,                             -- URL en Supabase Storage
  stock        int  not null default 0 check (stock >= 0),
  dias_minimos int  not null default 2,          -- días de anticipación
  cotizar      boolean not null default false,   -- p. ej. corporativos (sin precio fijo)
  ref          boolean not null default false,
  activo       boolean not null default true,
  orden        int  not null default 0,
  creado_en    timestamptz not null default now()
);

create table if not exists presentaciones (
  id          bigserial primary key,
  producto_id text not null references productos(id) on delete cascade,
  etiqueta    text not null,                     -- 'Box de 6'
  precio      numeric(10,2) not null check (precio >= 0),
  orden       int not null default 0,
  unique (producto_id, etiqueta)
);

create table if not exists opciones_producto (
  id          bigserial primary key,
  producto_id text not null references productos(id) on delete cascade,
  tipo        text not null check (tipo in ('sabor','decoracion')),
  valor       text not null,
  orden       int not null default 0,
  unique (producto_id, tipo, valor)
);

-- ---------- Cupones, zonas y ajustes ----------
create table if not exists cupones (
  codigo      text primary key,                  -- 'ELINAVIDAD'
  tipo        text not null check (tipo in ('pct','fixed')),
  valor       numeric(10,2) not null check (valor > 0),
  minimo      numeric(10,2) not null default 0,  -- compra mínima
  etiqueta    text,
  vigencia    text,                              -- texto mostrado: '1 – 24 dic'
  desde       date,
  hasta       date,
  activo      boolean not null default true
);

create table if not exists zonas_entrega (
  id      serial primary key,
  nombre  text not null unique,
  costo   numeric(10,2) not null check (costo >= 0),
  orden   int not null default 0,
  activo  boolean not null default true
);

create table if not exists ajustes (
  clave  text primary key,
  valor  jsonb not null
);

-- ---------- Pedidos ----------
create table if not exists pedidos (
  id               text primary key,             -- código visible, p. ej. 'EB-1234'
  creado_en        timestamptz not null default now(),
  estado           text not null default 'nuevo'
                   check (estado in ('nuevo','confirmado','preparacion','listo','entregado','cancelado')),
  estado_pago      text not null default 'pendiente'
                   check (estado_pago in ('pendiente','anticipo','pagado')),
  cliente_nombre   text not null,
  cliente_telefono text not null,
  metodo_entrega   text not null check (metodo_entrega in ('delivery','pickup')),
  zona_id          int  references zonas_entrega(id),
  zona_nombre      text,                         -- copia histórica
  direccion        text,
  referencia       text,
  metodo_pago      text not null check (metodo_pago in ('card','transfer','cash')),
  detalle_pago     jsonb,                        -- {brand,last4,auth} | {bank} | {cashWith,change}
                                                 -- NUNCA guardar número completo de tarjeta ni CVV
  cupon_codigo     text references cupones(codigo),
  cupon_snapshot   jsonb,                        -- datos del cupón al momento del pedido
  total_lista      numeric(10,2) not null default 0,
  promo            numeric(10,2) not null default 0,
  subtotal         numeric(10,2) not null default 0,
  descuento        numeric(10,2) not null default 0,
  envio            numeric(10,2) not null default 0,
  total            numeric(10,2) not null default 0,
  anticipo         numeric(10,2) not null default 0,
  notas_admin      text,
  demo             boolean not null default false
);
create index if not exists pedidos_creado_idx on pedidos (creado_en desc);
create index if not exists pedidos_estado_idx on pedidos (estado);

create table if not exists pedido_items (
  id               bigserial primary key,
  pedido_id        text not null references pedidos(id) on delete cascade,
  producto_id      text references productos(id),
  nombre           text not null,                -- copia histórica
  presentacion     text,
  sabor            text,
  decoracion       text,
  evento           text,
  nota             text,
  fecha_entrega    date,
  personalizado    boolean not null default false,
  cantidad         int not null check (cantidad > 0),
  precio_unitario  numeric(10,2) not null,
  total            numeric(10,2) not null
);
create index if not exists pedido_items_pedido_idx on pedido_items (pedido_id);

create table if not exists pedido_historial (
  id         bigserial primary key,
  pedido_id  text not null references pedidos(id) on delete cascade,
  evento     text not null,                      -- 'Pedido recibido desde la tienda en línea'
  creado_en  timestamptz not null default now()
);
create index if not exists pedido_historial_pedido_idx on pedido_historial (pedido_id);

-- ---------- Administradores ----------
-- Agrega aquí el user_id (Authentication -> Users) de quien maneja el panel.
create table if not exists administradores (
  user_id uuid primary key references auth.users(id) on delete cascade,
  nombre  text
);

create or replace function es_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from administradores where user_id = auth.uid());
$$;

-- Registrar cambios de estado automáticamente en el historial
create or replace function registrar_cambio_estado() returns trigger
language plpgsql as $$
begin
  if new.estado is distinct from old.estado then
    insert into pedido_historial (pedido_id, evento)
    values (new.id, 'Estado cambiado a: ' || new.estado);
  end if;
  if new.estado_pago is distinct from old.estado_pago then
    insert into pedido_historial (pedido_id, evento)
    values (new.id, 'Pago: ' || new.estado_pago);
  end if;
  return new;
end $$;

drop trigger if exists trg_pedidos_estado on pedidos;
create trigger trg_pedidos_estado after update on pedidos
  for each row execute function registrar_cambio_estado();

-- =====================================================================
-- crear_pedido: la tienda llama esta función (RPC) en lugar de insertar
-- directamente. Recalcula precios en el servidor, valida stock y cupón,
-- y descuenta existencias en una sola transacción.
--
-- Ejemplo de p_pedido:
-- { "cliente": {"nombre":"Ana","telefono":"9999-9999"},
--   "entrega": {"metodo":"delivery","zona_id":1,"direccion":"...","referencia":"..."},
--   "pago": {"metodo":"cash","detalle":{"cashWith":1000}},
--   "cupon": "ELINAVIDAD",
--   "items": [{"producto_id":"mini","presentacion":"4 a 6 porciones",
--              "sabor":"Chocolate","decoracion":"Navideña","cantidad":1,
--              "fecha_entrega":"2026-12-20","nota":""}] }
-- =====================================================================
create or replace function crear_pedido(p_pedido jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_id       text := 'EB-' || upper(substr(encode(gen_random_bytes(4),'hex'),1,6));
  v_item     jsonb;
  v_prod     productos%rowtype;
  v_precio   numeric(10,2);
  v_cant     int;
  v_sub      numeric(10,2) := 0;
  v_desc     numeric(10,2) := 0;
  v_envio    numeric(10,2) := 0;
  v_zona     zonas_entrega%rowtype;
  v_cupon    cupones%rowtype;
  v_metodo   text := p_pedido->'entrega'->>'metodo';
  v_dep_pct  numeric := coalesce((select (valor)::text::numeric from ajustes where clave = 'anticipo_pct'), 50);
  v_total    numeric(10,2);
begin
  if jsonb_array_length(coalesce(p_pedido->'items','[]')) = 0 then
    raise exception 'El pedido no tiene productos';
  end if;

  if v_metodo = 'delivery' then
    select * into v_zona from zonas_entrega
      where id = (p_pedido->'entrega'->>'zona_id')::int and activo;
    if not found then raise exception 'Zona de entrega no válida'; end if;
    v_envio := v_zona.costo;
  end if;

  insert into pedidos (id, cliente_nombre, cliente_telefono, metodo_entrega, zona_id, zona_nombre,
                       direccion, referencia, metodo_pago, detalle_pago)
  values (v_id,
          p_pedido->'cliente'->>'nombre', p_pedido->'cliente'->>'telefono',
          v_metodo, v_zona.id, v_zona.nombre,
          p_pedido->'entrega'->>'direccion', p_pedido->'entrega'->>'referencia',
          p_pedido->'pago'->>'metodo',
          (p_pedido->'pago'->'detalle') - 'number' - 'cvv');

  for v_item in select * from jsonb_array_elements(p_pedido->'items') loop
    v_cant := greatest(1, (v_item->>'cantidad')::int);

    select * into v_prod from productos where id = v_item->>'producto_id' and activo for update;
    if not found then raise exception 'Producto no disponible: %', v_item->>'producto_id'; end if;

    select precio into v_precio from presentaciones
      where producto_id = v_prod.id and etiqueta = v_item->>'presentacion';
    if v_precio is null then raise exception 'Presentación no válida para %', v_prod.nombre; end if;

    if not v_prod.cotizar then
      if v_prod.stock < v_cant then raise exception 'Sin existencias suficientes de %', v_prod.nombre; end if;
      update productos set stock = stock - v_cant where id = v_prod.id;
    end if;

    insert into pedido_items (pedido_id, producto_id, nombre, presentacion, sabor, decoracion,
                              evento, nota, fecha_entrega, personalizado, cantidad, precio_unitario, total)
    values (v_id, v_prod.id, v_prod.nombre, v_item->>'presentacion', v_item->>'sabor', v_item->>'decoracion',
            v_item->>'evento', v_item->>'nota', nullif(v_item->>'fecha_entrega','')::date,
            coalesce((v_item->>'personalizado')::boolean, false), v_cant, v_precio, v_precio * v_cant);

    v_sub := v_sub + v_precio * v_cant;
  end loop;

  if coalesce(p_pedido->>'cupon','') <> '' then
    select * into v_cupon from cupones
      where codigo = upper(p_pedido->>'cupon') and activo
        and (desde is null or current_date >= desde)
        and (hasta is null or current_date <= hasta);
    if found and v_sub >= v_cupon.minimo then
      v_desc := case when v_cupon.tipo = 'pct' then round(v_sub * v_cupon.valor / 100, 2)
                     else least(v_cupon.valor, v_sub) end;
    end if;
  end if;

  v_total := v_sub - v_desc + v_envio;

  update pedidos set
    total_lista = v_sub, subtotal = v_sub, descuento = v_desc, envio = v_envio, total = v_total,
    anticipo = round(v_total * v_dep_pct / 100, 2),
    cupon_codigo = case when v_desc > 0 then v_cupon.codigo end,
    cupon_snapshot = case when v_desc > 0 then to_jsonb(v_cupon) end,
    estado_pago = case when p_pedido->'pago'->>'metodo' = 'card' then 'pagado' else 'pendiente' end
  where id = v_id;

  insert into pedido_historial (pedido_id, evento) values (v_id, 'Pedido recibido desde la tienda en línea');

  return jsonb_build_object('id', v_id, 'subtotal', v_sub, 'descuento', v_desc,
                            'envio', v_envio, 'total', v_total);
end $$;

-- Consulta pública del estado de un pedido (requiere código + teléfono)
create or replace function consultar_pedido(p_id text, p_telefono text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', p.id, 'estado', p.estado, 'estado_pago', p.estado_pago,
                            'total', p.total, 'creado_en', p.creado_en,
                            'historial', (select jsonb_agg(jsonb_build_object('evento', h.evento, 'en', h.creado_en)
                                                          order by h.creado_en)
                                          from pedido_historial h where h.pedido_id = p.id))
  from pedidos p
  where p.id = p_id
    and regexp_replace(p.cliente_telefono, '\D', '', 'g') = regexp_replace(p_telefono, '\D', '', 'g');
$$;

-- =====================================================================
-- Seguridad (Row Level Security)
--  · Visitantes: leen el catálogo activo y crean pedidos solo vía RPC.
--  · Administradores: leen y modifican todo.
-- =====================================================================
alter table categorias        enable row level security;
alter table productos         enable row level security;
alter table presentaciones    enable row level security;
alter table opciones_producto enable row level security;
alter table cupones           enable row level security;
alter table zonas_entrega     enable row level security;
alter table ajustes           enable row level security;
alter table pedidos           enable row level security;
alter table pedido_items      enable row level security;
alter table pedido_historial  enable row level security;
alter table administradores   enable row level security;

-- Lectura pública del catálogo
drop policy if exists "catalogo publico" on categorias;
create policy "catalogo publico" on categorias for select using (true);
drop policy if exists "catalogo publico" on productos;
create policy "catalogo publico" on productos for select using (activo or es_admin());
drop policy if exists "catalogo publico" on presentaciones;
create policy "catalogo publico" on presentaciones for select using (true);
drop policy if exists "catalogo publico" on opciones_producto;
create policy "catalogo publico" on opciones_producto for select using (true);
drop policy if exists "catalogo publico" on zonas_entrega;
create policy "catalogo publico" on zonas_entrega for select using (activo or es_admin());
drop policy if exists "catalogo publico" on ajustes;
create policy "catalogo publico" on ajustes for select using (true);
-- Los cupones NO se listan públicamente: se validan dentro de crear_pedido
-- (y con validar_cupon abajo), para que nadie vea todos los códigos.

-- Acceso total para administradores
do $$
declare t text;
begin
  foreach t in array array['categorias','productos','presentaciones','opciones_producto','cupones',
                           'zonas_entrega','ajustes','pedidos','pedido_items','pedido_historial','administradores']
  loop
    execute format('drop policy if exists "admin total" on %I', t);
    execute format('create policy "admin total" on %I for all using (es_admin()) with check (es_admin())', t);
  end loop;
end $$;

-- Validar un cupón desde la tienda sin exponer la lista
create or replace function validar_cupon(p_codigo text, p_subtotal numeric) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('codigo', codigo, 'tipo', tipo, 'valor', valor, 'minimo', minimo,
                            'etiqueta', etiqueta, 'valido', p_subtotal >= minimo)
  from cupones
  where codigo = upper(p_codigo) and activo
    and (desde is null or current_date >= desde)
    and (hasta is null or current_date <= hasta);
$$;

grant execute on function crear_pedido(jsonb)            to anon, authenticated;
grant execute on function consultar_pedido(text, text)   to anon, authenticated;
grant execute on function validar_cupon(text, numeric)   to anon, authenticated;

-- Tiempo real para que el panel vea pedidos nuevos al instante
do $$ begin
  alter publication supabase_realtime add table pedidos;
exception when others then null;
end $$;
