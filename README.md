# El árbol de Trix

Página estática (`index.html` + `config.js`) con Supabase como base de datos.
No necesita build ni instalar nada.

Cómo funciona: cualquiera puede dejar un regalo (mensaje, foto, GIF o video de hasta 5 MB),
pero el contenido **solo lo puede leer Trix, con sesión iniciada, a partir del 25 de diciembre**
(00:00 en la zona horaria que configures). Los demás ven las cajas, pero ni la página ni la API
les devuelven el mensaje, el nombre ni el archivo, aunque cambien la hora de su dispositivo.

## 1. Crear el proyecto en Supabase

1. Entra a supabase.com → **New project** (plan gratis).
2. Abre **SQL Editor**, pega todo `setup.sql`, cambia las 2 líneas marcadas con
   `<<< CAMBIAR` (tu correo y tu zona horaria) y pulsa **Run**.
3. **Authentication → Users → Add user → Create new user**: pon tu correo y una contraseña,
   y marca *Auto Confirm User*. Con esa cuenta entrarás como Trix.
4. **Authentication → Sign In / Providers**: desactiva *Allow new users to sign up*.
5. **Project Settings → API**: copia la *Project URL* y la clave pública
   (*publishable* o *anon*) dentro de `config.js`.

## 2. Subir a GitHub

```
git init
git add .
git commit -m "El árbol de Trix"
git branch -M main
git remote add origin https://github.com/TU_USUARIO/arbol-de-trix.git
git push -u origin main
```

## 3. Publicar

- **Vercel**: vercel.com → Add New → Project → importa el repo → Deploy.
- **GitHub Pages**: Settings → Pages → Branch `main` / `/ (root)`.

## Roblox, Free Fire y Steam

En `config.js`, dentro de `window.TRIX`, llena lo que quieras mostrar. Cada bloque
solo aparece en la página si tiene datos:

- **Roblox**: crea uno o más *game passes* en Roblox (Creator Hub → tu experiencia → Monetización → Pases)
  y pega el enlace de cada uno en `pases`. Roblox se queda con parte de cada compra.
- **Free Fire**: tu nombre y tu ID; la página trae un botón para copiarlo.
- **Steam**: tu usuario, el enlace a tu perfil y el de tu lista de deseos. Para que otros vean
  la lista, en Steam → Perfil → Editar → Configuración de privacidad, "Detalles del juego" debe ser público.

## Modo Trix (borrar regalos)

Abre tu página con `#trix` al final (por ejemplo `https://tu-pagina.vercel.app/#trix`)
e inicia sesión con el correo y contraseña del paso 1.3. Desde el 25 podrás abrir y leer
todos los regalos (y eliminarlos). Antes del 25 el contenido sigue oculto, incluso para ti.
La sesión dura 1 hora.

## Probar antes del 25

Para ver cómo se abre un regalo, en Supabase → SQL Editor (luego entra con `#trix` para leerlos):

```sql
update public.gifts set unlock_at = now();
```

Para volver a bloquearlos:

```sql
update public.gifts set unlock_at = public.christmas_for(created_at);
```

## Notas

- La clave pública en `config.js` puede estar en el repo: lo que protege los datos son las
  reglas del SQL, no esa clave.
- Los proyectos gratis de Supabase se pausan tras 7 días sin actividad; si pasa, se reactivan
  con un clic desde el panel.
- Si recibes spam, puedes añadir Cloudflare Turnstile al formulario más adelante.
