# Eli's Baking · Catálogo Navideño 2026

Tienda en línea para **Eli's Baking** (Desserts & Cakes, La Ceiba, Atlántida).
Proyecto de Comercio Electrónico · CEUTEC · Sección 416 · Grupo 1.

- **Tienda:** https://vargasleda382-hub.github.io/elis-baking/
- **Panel administrativo:** https://vargasleda382-hub.github.io/elis-baking/admin.html
  (también en https://vargasleda382-hub.github.io/elis-baking/#admin)

Los pagos son simulados: no se cobra nada de verdad.

## Archivos
| Archivo | Qué es |
|---|---|
| `index.html` | Tienda completa (y el panel en `#admin`). Todo en un solo archivo: estilos, íconos, imágenes y código. |
| `admin.html` | Panel administrativo como página propia. |
| `database/schema.sql` | Estructura de la base de datos, seguridad (RLS) y la función `create_order`. |
| `database/seed.sql` | Catálogo, presentaciones, cupones, zonas de delivery y ajustes. |
| `.nojekyll` | Le dice a GitHub Pages que publique los archivos tal cual. |
| `.gitignore` | Archivos que no se suben (por ejemplo `.env`). |

## Qué incluye

**Tienda (`index.html`)**
- Inicio con el logo, los colores de la marca y nieve que cae.
- Catálogo con filtros por categoría, buscador, etiquetas ("Más pedido", "Promoción") y existencias.
- Detalle de cada producto con presentaciones, sabores, decoraciones, promoción y días de anticipación.
- "Personalizar tu pedido": presentación, sabor (Red velvet +L. 50), decoración, mensaje en el producto,
  nota, cantidad y fecha de entrega (respeta los días mínimos), con resumen y precio en tiempo real.
- Promoción **2 Box de 6 Christmas Cookies por L. 450**.
- Carrito y pago: cupones con fechas de validez y compra mínima, delivery por zona o retiro gratis,
  pago con tarjeta (simulada), transferencia o efectivo (con "¿con cuánto paga?" y cambio).
- Anticipo del **40% solo si el total llega a L. 3,000**.
- Comprobante con N.º de pedido `ELI-MMDD-1234` y botón para enviarlo por WhatsApp.
- Contacto: WhatsApp, Instagram, TikTok, punto de retiro con mapa, horario y formulario.
- Se adapta al celular.

**Panel (`admin.html` y `index.html#admin`)**
- Con Supabase: entra con correo y contraseña. Sin Supabase: modo demo con PIN **2026**.
- Lista "Pendientes" (oculta entregados y cancelados) y pestañas por estado:
  Nuevo, Confirmado, En preparación, Realizado, Entregado y Cancelados. Contador de pedidos nuevos.
- Buscador (cliente, N.º de pedido, teléfono) y filtros por entrega, pago y tipo (personalizado / catálogo).
- Indicadores: pedidos, ventas, descuentos y cobros pendientes.
- "Ver detalle completo": cliente, entrega, productos, totales, pago, historial e Imprimir.
- Botones "Marcar como realizado" → "Pedido entregado", "Cancelar pedido" / "Reactivar pedido",
  pasos de estado y estado del pago (pendiente / anticipo recibido / pagado).
- Pestañas: Estadísticas, Productos (stock y ventas) y Cupones (vigente / vencido / próximo).
- Se actualiza solo cada 20 segundos. Si un cambio no se guarda, se revierte y avisa.

## Cupones de prueba
| Cupón | Beneficio | Compra mínima | Válido |
|---|---|---|---|
| ELIGRACIAS | 10% (Thanksgiving) | — | 23 – 26 nov 2026 |
| ELIBLACK15 | 15% (Black Friday) | L. 400 | 27 – 30 nov 2026 |
| ELICYBER | L. 50 (Cyber Monday) | L. 500 | 30 nov 2026 |
| ELINAVIDAD | L. 75 (Navidad) | L. 700 | 1 – 24 dic 2026 |

Fuera de sus fechas, el cupón se rechaza con un aviso ("venció el…" o "es válido desde el…").

Tarjeta de prueba: `4242 4242 4242 4242`, vencimiento `12/28`, CVV `123`.

## Cómo probarlo (sin base de datos)
1. Abre `index.html` (doble clic) o la página publicada.
2. **Tienda:** agrega 2 *Christmas Cookies – Box de 6* (cuestan L. 450 por la promoción), personaliza
   un *Mini Cake* en Red velvet con un mensaje, aplica `ELINAVIDAD`, elige efectivo y confirma.
   Verás el comprobante `ELI-…` y el botón de WhatsApp. Un pedido de L. 3,000 o más muestra el anticipo del 40%.
3. **Panel:** abre `index.html#admin` en la misma pestaña (o `admin.html` en el mismo navegador),
   PIN `2026`. Tu pedido aparece en "Pendientes". Prueba "Marcar como realizado" y luego "Pedido entregado".

En modo demo cada navegador guarda sus propios datos. Para compartir pedidos entre dispositivos,
conecta Supabase.

## Base de datos (Supabase, gratis)

### 1. Crear el proyecto
1. Entra a [supabase.com](https://supabase.com) → **Start your project** → crea una cuenta.
2. **New project**: ponle un nombre (ej. `elis-baking`), una contraseña de base de datos (guárdala)
   y la región más cercana. Espera 1–2 minutos.

### 2. Ejecutar los SQL
1. Menú izquierdo → **SQL Editor** → **New query**.
2. Abre `database/schema.sql`, copia **todo**, pégalo y toca **Run**. Debe decir *Success*.
3. **New query** otra vez → pega todo `database/seed.sql` → **Run**.
4. Revisa en **Table Editor** que existan `products`, `orders`, etc.

Los dos archivos se pueden volver a ejecutar sin duplicar nada.

### 3. Crear el usuario del panel y cerrar el registro
1. **Authentication → Users → Add user → Create new user**: escribe el correo y la contraseña de Eli,
   marca **Auto Confirm User** y toca **Create user**.
2. **Authentication → Sign In / Providers** (o **Settings**): desactiva **Allow new users to sign up**
   y guarda. Deja también desactivado **Allow anonymous sign-ins**.
   Esto es importante: cualquier usuario con sesión iniciada tiene acceso total a los pedidos.

### 4. Conectar la tienda y el panel
1. **Project Settings → API Keys** (o **Data API**): copia la **Project URL** y la
   **publishable key** (o la *anon public key*).
2. En `index.html` **y** en `admin.html` busca `const SB_URL = ''` y `const SB_KEY = ''`
   (al inicio del bloque "base de datos (Supabase)") y pega los valores entre las comillas:
   ```js
   const SB_URL = 'https://abcdxyz.supabase.co';
   const SB_KEY = 'sb_publishable_...';
   ```
3. **Nunca** pongas la `service_role` / *secret key*: esa clave salta toda la seguridad.
4. Sube los cambios a GitHub (ver abajo).

Con eso:
- La tienda lee stock, precios, promociones y ajustes de la base de datos y registra cada pedido con
  `create_order`. El servidor recalcula todos los precios, el cupón, el envío y el anticipo, revisa y
  descuenta el stock y genera el N.º de pedido, así que nadie puede mandar precios alterados.
- El panel pide correo y contraseña (el usuario del paso 3) y muestra los pedidos de todos los clientes.

### Cómo está protegida
- Los visitantes solo **leen** el catálogo, las zonas y los ajustes, y crean pedidos **solo** con `create_order`.
- Los cupones y los pedidos no son públicos.
- Se guardan solo la marca y los últimos 4 dígitos de la tarjeta, nunca el número completo ni el CVV.
- Cada cambio de estado o de pago queda en `order_history` automáticamente.

### Cambiar precios, stock o cupones
En Supabase → **Table Editor** → edita `products` (stock), `product_presentations` (precios y promociones),
`coupons`, `delivery_zones` o `settings` (`deposit_pct`, `deposit_min`, `flavor_surcharges`).
La tienda toma el stock, los precios, las promociones y el anticipo de la base de datos.
Los cupones y las zonas que se muestran en la página están en el objeto `DATA` de `index.html` y `admin.html`:
si los cambias en la base, cámbialos también ahí.

## Publicar en GitHub Pages
1. Sube `index.html`, `admin.html`, la carpeta `database/`, `README.md`, `.nojekyll` y `.gitignore`
   a la raíz del repositorio `elis-baking` (con `git push`, GitHub Desktop o **Add file → Upload files**).
2. En GitHub: **Settings → Pages**.
3. **Build and deployment → Source**: **Deploy from a branch**.
4. **Branch**: `main` y carpeta `/ (root)` → **Save**.
5. Espera 1–2 minutos y recarga: el enlace aparece arriba en esa misma página.
