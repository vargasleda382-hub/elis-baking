-- =====================================================================
-- Eli's Baking · Datos iniciales (catálogo navideño 2026)
-- Copiado del objeto DATA de index.html. Ejecutar después de schema.sql.
-- Se puede volver a ejecutar sin duplicar datos.
-- =====================================================================

insert into categorias (nombre, orden) values
  ('Pasteles',1),('Cupcakes',2),('Brownies',3),('Galletas',4),
  ('Combos',5),('DIY Kits',6),('Corporativos',7)
on conflict (nombre) do update set orden = excluded.orden;

insert into productos (id, categoria, nombre, insignia, descripcion, stock, dias_minimos, cotizar, ref, orden) values
  ('mini','Pasteles','Mini Cake Navideño','Mini Cake Navideño',
   'Torta rellena de dulce, decorada a mano con motivos navideños, del sabor que prefieras. Ideal para una cena íntima o para regalar.',10,3,false,false,1),
  ('doble','Pasteles','Mini Cake Doble','Doble Dulzura',
   'Dos tortitas del sabor que prefieras con relleno profesional y decoración navideña delicada, para compartir en familia.',8,3,false,false,2),
  ('medium','Pasteles','Medium Cake Navideño','Pastel de Celebración',
   'Dos tortas medianas con sabor y relleno profesional, coronadas con lazos y guirnaldas navideñas: el centro de tu mesa.',5,4,false,false,3),
  ('cupcakes','Cupcakes','Christmas Cupcakes','Cupcake Box Navideña',
   'Coronas, renos y galletas de jengibre: cada cupcake de la caja lleva un diseño navideño distinto.',15,2,false,false,4),
  ('brownies','Brownies','Christmas Brownies','Brownie Box',
   'Brownies personalizados con toppings de dulce de leche, en sabores variados y decorados como arbolitos de Navidad.',15,2,false,false,5),
  ('cookies','Galletas','Christmas Cookies','Galletas decoradas',
   'Galletas de mantequilla con formas navideñas, decoradas a mano con glaseado. Perfectas para intercambios.',20,2,false,true,6),
  ('mixbox','Combos','Mix Holiday Box','Para regalar',
   'Una caja de regalo con un poco de todo: cupcakes, brownies y galletas navideñas, con lazo y tarjeta.',10,3,false,true,7),
  ('combo','Combos','Mini Cake + Cupcakes','Combo',
   'Un Mini Cake Navideño acompañado de un box de 4 Christmas Cupcakes: el combo perfecto para celebrar.',8,3,false,true,8),
  ('house','DIY Kits','DIY Cookie House Kit','Arma tu casita',
   'Kit para armar y decorar tu propia casita de galleta de jengibre en familia: una tradición deliciosa.',8,3,false,true,9),
  ('diy','DIY Kits','DIY Christmas Cookie','Decora tu Navidad',
   'Galletas de mantequilla navideñas listas para que las decores en familia. Un regalo que se disfruta dos veces.',12,2,false,false,10),
  ('corp','Corporativos','Pedidos corporativos','Súper precios',
   'Brownies, galletas, cupcakes, pasteles y boquitas para empresas de 10 a 50 personas, con precios especiales al por mayor.',0,2,true,false,11)
on conflict (id) do update set
  categoria = excluded.categoria, nombre = excluded.nombre, insignia = excluded.insignia,
  descripcion = excluded.descripcion, dias_minimos = excluded.dias_minimos,
  cotizar = excluded.cotizar, ref = excluded.ref, orden = excluded.orden;
-- (el stock no se sobrescribe al re-ejecutar, para no perder existencias reales)

insert into presentaciones (producto_id, etiqueta, precio, orden) values
  ('mini','4 a 6 porciones',400,1),
  ('doble','8 porciones',700,1),
  ('medium','12 a 15 porciones',1500,1),
  ('cupcakes','Box de 4',280,1), ('cupcakes','Box de 6',380,2),
  ('brownies','Box de 4',300,1), ('brownies','Box de 6',400,2),
  ('cookies','Box de 6',250,1),  ('cookies','Box de 12',450,2),
  ('mixbox','Caja surtida',550,1),
  ('combo','Mini cake + box de 4',620,1),
  ('house','Kit casita',650,1),
  ('diy','Kit para decorar',450,1),
  ('corp','10 a 50 personas',0,1)
on conflict (producto_id, etiqueta) do update set precio = excluded.precio, orden = excluded.orden;

insert into opciones_producto (producto_id, tipo, valor, orden)
select p, t, v, o from (values
  ('mini','sabor','Vainilla',1),('mini','sabor','Chocolate',2),('mini','sabor','Red velvet',3),
  ('mini','decoracion','Navideña',1),('mini','decoracion','Roja y dorada',2),('mini','decoracion','Blanca nevada',3),
  ('doble','sabor','Vainilla',1),('doble','sabor','Chocolate',2),('doble','sabor','Red velvet',3),
  ('doble','decoracion','Navideña',1),('doble','decoracion','Roja y dorada',2),('doble','decoracion','Blanca nevada',3),
  ('medium','sabor','Vainilla',1),('medium','sabor','Chocolate',2),('medium','sabor','Red velvet',3),
  ('medium','decoracion','Navideña',1),('medium','decoracion','Roja y dorada',2),('medium','decoracion','Blanca nevada',3),
  ('cupcakes','sabor','Vainilla',1),('cupcakes','sabor','Chocolate',2),('cupcakes','sabor','Mixtos',3),
  ('cupcakes','decoracion','Diseños surtidos',1),('cupcakes','decoracion','Rojo y dorado',2),
  ('brownies','sabor','Clásico',1),('brownies','sabor','Dulce de leche',2),('brownies','sabor','Mixtos',3),
  ('cookies','decoracion','Surtidas',1),('cookies','decoracion','Rojo y dorado',2),('cookies','decoracion','Blancas nevadas',3),
  ('combo','sabor','Vainilla',1),('combo','sabor','Chocolate',2),('combo','sabor','Red velvet',3)
) as x(p,t,v,o)
on conflict (producto_id, tipo, valor) do nothing;

insert into cupones (codigo, tipo, valor, minimo, etiqueta, vigencia, desde, hasta) values
  ('ELIGRACIAS','pct',10,0,  '10% de descuento · Thanksgiving','23 – 26 nov','2026-11-23','2026-11-26'),
  ('ELIBLACK15','pct',15,400,'15% de descuento · Black Friday','27 – 30 nov','2026-11-27','2026-11-30'),
  ('ELICYBER','fixed',50,500,'L. 50 de descuento · Cyber Monday','30 nov',  '2026-11-30','2026-11-30'),
  ('ELINAVIDAD','fixed',75,700,'L. 75 de descuento · Navidad','1 – 24 dic',  '2026-12-01','2026-12-24')
on conflict (codigo) do update set
  tipo = excluded.tipo, valor = excluded.valor, minimo = excluded.minimo, etiqueta = excluded.etiqueta,
  vigencia = excluded.vigencia, desde = excluded.desde, hasta = excluded.hasta;

insert into zonas_entrega (nombre, costo, orden) values
  ('Centro de La Ceiba',50,1),('Colonias cercanas',70,2),('Periferia de La Ceiba',100,3)
on conflict (nombre) do update set costo = excluded.costo, orden = excluded.orden;

insert into ajustes (clave, valor) values
  ('anticipo_pct', '50'),
  ('whatsapp', '"50496010059"')
on conflict (clave) do update set valor = excluded.valor;
