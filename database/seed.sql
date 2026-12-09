-- =====================================================================
-- Eli's Baking · Datos iniciales (catálogo navideño 2026)
-- Ejecutar DESPUÉS de schema.sql (SQL Editor → pegar → Run).
-- Se puede volver a ejecutar sin duplicar: actualiza lo que ya existe.
-- El stock NO se sobrescribe al re-ejecutar, para no perder existencias reales.
-- Mantener estos datos iguales al objeto DATA de index.html y admin.html.
-- =====================================================================

insert into products (id, category, name, badge, tag, description, stock, min_days, quote, flavors, decorations, sort) values
  ('mini','Pasteles','Mini Cake Navideño','Mini Cake Navideño','Más pedido',
   'Torta rellena de dulce, decorada a mano con motivos navideños, del sabor que prefieras. Ideal para una cena íntima o para regalar.',
   10, 3, false, array['Vainilla','Chocolate','Red velvet'], array['Navideña','Roja y dorada','Blanca nevada'], 1),
  ('doble','Pasteles','Mini Cake Doble','Doble Dulzura',null,
   'Dos tortitas del sabor que prefieras con relleno profesional y decoración navideña delicada, para compartir en familia.',
   8, 3, false, array['Vainilla','Chocolate','Red velvet'], array['Navideña','Roja y dorada','Blanca nevada'], 2),
  ('medium','Pasteles','Medium Cake Navideño','Pastel de Celebración',null,
   'Dos tortas medianas con sabor y relleno profesional, coronadas con lazos y guirnaldas navideñas: el centro de tu mesa.',
   5, 4, false, array['Vainilla','Chocolate','Red velvet'], array['Navideña','Roja y dorada','Blanca nevada'], 3),
  ('cupcakes','Cupcakes','Christmas Cupcakes','Cupcake Box Navideña','Más pedido',
   'Coronas, renos y galletas de jengibre: cada cupcake de la caja lleva un diseño navideño distinto.',
   15, 2, false, array['Vainilla','Chocolate','Mixtos'], array['Diseños surtidos','Rojo y dorado'], 4),
  ('brownies','Brownies','Christmas Brownies','Brownie Box',null,
   'Brownies personalizados con toppings de dulce de leche, en sabores variados y decorados como arbolitos de Navidad.',
   15, 2, false, array['Clásico','Dulce de leche','Mixtos'], '{}', 5),
  ('cookies','Galletas','Christmas Cookies','Galletas decoradas',null,
   'Galletas de mantequilla con formas navideñas, decoradas a mano con glaseado. Perfectas para intercambios.',
   20, 2, false, '{}', array['Surtidas','Rojo y dorado','Blancas nevadas'], 6),
  ('mixbox','Combos','Mix Holiday Box','Para regalar',null,
   'Una caja de regalo con un poco de todo: cupcakes, brownies y galletas navideñas, con lazo y tarjeta.',
   10, 3, false, '{}', '{}', 7),
  ('combo','Combos','Mini Cake + Cupcakes','Combo',null,
   'Un Mini Cake Navideño acompañado de un box de 4 Christmas Cupcakes: el combo perfecto para celebrar.',
   8, 3, false, array['Vainilla','Chocolate','Red velvet'], '{}', 8),
  ('house','DIY Kits','DIY Cookie House Kit','Arma tu casita',null,
   'Kit para armar y decorar tu propia casita de galleta de jengibre en familia: una tradición deliciosa.',
   8, 3, false, '{}', '{}', 9),
  ('diy','DIY Kits','DIY Christmas Cookie','Decora tu Navidad',null,
   'Galletas de mantequilla navideñas listas para que las decores en familia. Un regalo que se disfruta dos veces.',
   12, 2, false, '{}', '{}', 10),
  ('corp','Corporativos','Pedidos corporativos','Súper precios',null,
   'Brownies, galletas, cupcakes, pasteles y boquitas para empresas de 10 a 50 personas, con precios especiales al por mayor.',
   0, 2, true, '{}', '{}', 11)
on conflict (id) do update set
  category = excluded.category, name = excluded.name, badge = excluded.badge, tag = excluded.tag,
  description = excluded.description, min_days = excluded.min_days, quote = excluded.quote,
  flavors = excluded.flavors, decorations = excluded.decorations, sort = excluded.sort;

-- Presentaciones y precios. promo_qty / promo_price = promoción "N por L. X".
insert into product_presentations (product_id, label, price, promo_qty, promo_price, sort) values
  ('mini','4 a 6 porciones',400,null,null,1),
  ('doble','8 porciones',700,null,null,1),
  ('medium','12 a 15 porciones',1500,null,null,1),
  ('cupcakes','Box de 4',280,null,null,1), ('cupcakes','Box de 6',380,null,null,2),
  ('brownies','Box de 4',300,null,null,1), ('brownies','Box de 6',400,null,null,2),
  ('cookies','Box de 6',250,2,450,1),          -- 2 Box de 6 por L. 450
  ('cookies','Box de 12',450,null,null,2),
  ('mixbox','Caja surtida',550,null,null,1),
  ('combo','Mini cake + box de 4',620,null,null,1),
  ('house','Kit casita',650,null,null,1),
  ('diy','Kit para decorar',450,null,null,1),
  ('corp','10 a 50 personas',0,null,null,1)
on conflict (product_id, label) do update set
  price = excluded.price, promo_qty = excluded.promo_qty, promo_price = excluded.promo_price, sort = excluded.sort;

-- Cupones de temporada (fechas en hora de Honduras)
insert into coupons (code, type, value, min_purchase, label, valid_text, valid_from, valid_to) values
  ('ELIGRACIAS','pct',  10,   0,'10% de descuento · Thanksgiving', '23 – 26 nov','2026-11-23','2026-11-26'),
  ('ELIBLACK15','pct',  15, 400,'15% de descuento · Black Friday', '27 – 30 nov','2026-11-27','2026-11-30'),
  ('ELICYBER',  'fixed',50, 500,'L. 50 de descuento · Cyber Monday','30 nov',     '2026-11-30','2026-11-30'),
  ('ELINAVIDAD','fixed',75, 700,'L. 75 de descuento · Navidad',    '1 – 24 dic', '2026-12-01','2026-12-24')
on conflict (code) do update set
  type = excluded.type, value = excluded.value, min_purchase = excluded.min_purchase, label = excluded.label,
  valid_text = excluded.valid_text, valid_from = excluded.valid_from, valid_to = excluded.valid_to;

-- Zonas de delivery
insert into delivery_zones (name, cost, sort) values
  ('Centro de La Ceiba',50,1), ('Colonias cercanas',70,2), ('Periferia de La Ceiba',100,3)
on conflict (name) do update set cost = excluded.cost, sort = excluded.sort;

-- Ajustes
insert into settings (key, value) values
  ('deposit_pct',       '40'),                       -- % de anticipo...
  ('deposit_min',       '3000'),                     -- ...solo si el total llega a L. 3,000
  ('flavor_surcharges', '{"Red velvet": 50}'),       -- recargo por sabor (L.)
  ('order_prefix',      '"ELI"'),                    -- N.º de pedido: ELI-MMDD-1234
  ('business',          '{"name": "Eli''s Baking", "city": "La Ceiba, Atlántida", "currency": "L.",
                          "whatsapp": "+504 9601-0059", "instagram": "@elis.baking",
                          "pickup": "Col. Las Delicias, frente al Hotel Atlántico",
                          "hours": "Lunes a sábado, 10:00 a.m. – 5:00 p.m."}')
on conflict (key) do update set value = excluded.value;
