# Eli's Baking · Catálogo Navideño 2026

Prototipo de tienda en línea para **Eli's Baking** (Desserts & Cakes, La Ceiba, Atlántida).
Proyecto de Comercio Electrónico · CEUTEC · Sección 416 · Grupo 1.

**Sitio publicado:** https://vargasleda382-hub.github.io/elis-baking/
**Panel administrativo:** https://vargasleda382-hub.github.io/elis-baking/admin.html

## Archivos
| Archivo | Qué es |
|---|---|
| `index.html` | Tienda: catálogo, carrito, cupones, entrega y pago |
| `admin.html` | Panel administrativo: pedidos, estados, pagos y existencias |
| `database/schema.sql` | Estructura de la base de datos (PostgreSQL / Supabase) |
| `database/seed.sql` | Catálogo, cupones y zonas de entrega iniciales |

## Qué incluye
- Inicio con logo navideño oficial y efecto de nieve
- Catálogo con 11 productos, filtros, buscador y existencias simuladas
- Personalizar pedido con resumen en tiempo real
- Carrito y pago: cupones, delivery o retiro, pago simulado (tarjeta, transferencia o efectivo) y comprobante con envío por WhatsApp
- Contacto con WhatsApp, Instagram, TikTok, ubicación y formulario
- Panel administrativo con pedidos, cambio de estado, pagos y existencias

Los pagos y las existencias son simulados: no se realizan cobros reales.

## Cupones de prueba
| Cupón | Beneficio | Compra mínima |
|---|---|---|
| ELIGRACIAS | 10% (Thanksgiving) | — |
| ELIBLACK15 | 15% (Black Friday) | L. 400 |
| ELICYBER | L. 50 (Cyber Monday) | L. 500 |
| ELINAVIDAD | L. 75 (Navidad) | L. 700 |

Tarjeta de prueba: `4242 4242 4242 4242`, vencimiento `12/28`, CVV `123`.

## Base de datos

Hoy las páginas guardan stock y pedidos en el navegador (`localStorage`), así que
cada dispositivo ve datos distintos. La base de datos en `database/` centraliza todo:

- **Catálogo:** `categorias`, `productos`, `presentaciones`, `opciones_producto` (sabores y decoraciones)
- **Ventas:** `pedidos`, `pedido_items`, `pedido_historial`
- **Configuración:** `cupones`, `zonas_entrega`, `ajustes`
- **Acceso:** `administradores`

Funciones públicas (las llama la tienda):

- `crear_pedido(jsonb)`: recalcula precios en el servidor, valida stock y cupón, descuenta existencias
- `validar_cupon(codigo, subtotal)`: comprueba un cupón sin exponer la lista de códigos
- `consultar_pedido(id, telefono)`: el cliente ve el estado de su pedido

Seguridad: los visitantes solo leen el catálogo y crean pedidos por `crear_pedido`;
solo los usuarios en `administradores` ven y editan pedidos. No se guarda el número
completo de tarjeta ni el CVV.

### Instalación (Supabase, gratis)
1. Crea un proyecto en [supabase.com](https://supabase.com).
2. **SQL Editor** → pega `database/schema.sql` → **Run**.
3. Igual con `database/seed.sql`.
4. **Authentication → Users** → crea el usuario del panel y copia su ID.
5. En el SQL Editor: `insert into administradores (user_id, nombre) values ('ID-COPIADO', 'Eli');`
6. **Storage** → crea un bucket público `productos` para las fotos y guarda la URL en `productos.imagen_url`.
7. **Project Settings → API Keys** → copia la URL del proyecto y la *publishable key* (o *anon key*)
   y ponlas en `SB_URL` y `SB_KEY`, al inicio del `<script>` de `admin.html`.
   Con eso el panel pide correo y contraseña (el usuario del paso 4) y lee los pedidos
   de la base de datos. Si se dejan vacías, el panel sigue funcionando con el PIN `2026`
   y los pedidos guardados en el navegador.

## Cómo desplegar en GitHub Pages
1. Sube los archivos y `.nojekyll` a la raíz del repositorio `elis-baking`.
2. Ve a **Settings → Pages**.
3. En **Build and deployment → Source** elige **Deploy from a branch**.
4. En **Branch** elige **main** y la carpeta **/ (root)**, y toca **Save**.
5. Espera 1–2 minutos y recarga: aparecerá el enlace del sitio.
