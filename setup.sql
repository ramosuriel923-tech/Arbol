-- =====================================================================
--  El árbol de Trix · configuración de Supabase
--  Pega TODO esto en Supabase → SQL Editor → Run.
--  Antes de ejecutar, cambia las 2 líneas marcadas con  <<< CAMBIAR
-- =====================================================================

-- Tu correo (el de la cuenta con la que entrarás como Trix)
create or replace function public.is_owner() returns boolean
language sql stable as $$
  select lower(coalesce(auth.jwt()->>'email','')) = lower('TU_CORREO@ejemplo.com')  -- <<< CAMBIAR
$$;

-- Zona horaria en la que se abren los regalos (el 25 a las 00:00 de aquí)
create or replace function public.unlock_tz() returns text
language sql immutable as $$
  select 'America/Mexico_City'  -- <<< CAMBIAR (ej: Europe/Madrid, America/Bogota, America/Argentina/Buenos_Aires)
$$;

-- ---------------------------------------------------------------------
-- Tabla de regalos. Sin políticas RLS: nadie puede leerla ni escribirla
-- directamente; todo pasa por las funciones de abajo.
-- ---------------------------------------------------------------------
create table if not exists public.gifts (
  id         bigint generated always as identity primary key,
  style      smallint    not null default 0,
  message    text        not null default '',
  sender     text        not null default '',
  media_path text,
  unlock_at  timestamptz not null,
  created_at timestamptz not null default now()
);
alter table public.gifts enable row level security;
revoke all on public.gifts from anon, authenticated;

-- El 25 de diciembre (00:00) del año de "ts"; si ya pasó, devuelve "ts" (se abre al instante)
create or replace function public.christmas_for(ts timestamptz) returns timestamptz
language sql stable as $$
  select greatest(ts, make_timestamptz(
    extract(year from (ts at time zone public.unlock_tz()))::int, 12, 25, 0, 0, 0, public.unlock_tz()))
$$;

-- Lista el árbol. El mensaje, el nombre y el archivo SOLO salen cuando
-- ya llegó la hora de abrir Y quien pregunta es Trix con sesión iniciada
-- (lo decide el servidor, no el navegador).
create or replace function public.get_tree() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'now', now(),
    'next_unlock', (select case when c > now() then c end from (select public.christmas_for(now()) as c) s),
    'gifts', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', id,
        'style', style,
        'unlock_at', unlock_at,
        'opened', now() >= unlock_at,
        'message',    case when now() >= unlock_at and public.is_owner() then message end,
        'sender',     case when now() >= unlock_at and public.is_owner() then sender end,
        'media_path', case when now() >= unlock_at and public.is_owner() then media_path end
      ) order by id desc) from public.gifts), '[]'::jsonb)
  )
$$;

-- Dejar un regalo (cualquiera). Valida todo en el servidor.
create or replace function public.add_gift(p_style int, p_message text, p_sender text, p_media text default null)
returns bigint language plpgsql security definer set search_path = public as $$
declare v_id bigint;
begin
  p_message := left(btrim(regexp_replace(coalesce(p_message,''), '<[^>]*>', '', 'g')), 500);
  p_sender  := left(btrim(regexp_replace(coalesce(p_sender,''),  '<[^>]*>', '', 'g')), 40);
  if p_media is not null and p_media !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|gif|webp|mp4|webm)$' then
    raise exception 'Archivo no válido';
  end if;
  if p_message = '' and p_media is null then
    raise exception 'El regalo está vacío';
  end if;
  if (select count(*) from public.gifts where created_at > now() - interval '1 minute') >= 30 then
    raise exception 'Demasiados regalos a la vez, intenta en un momento';
  end if;
  insert into public.gifts (style, message, sender, media_path, unlock_at)
  values (greatest(0, least(5, coalesce(p_style, 0))), p_message, p_sender, p_media, public.christmas_for(now()))
  returning id into v_id;
  return v_id;
end $$;

-- Eliminar un regalo (solo Trix). Devuelve la ruta del archivo para borrarlo.
create or replace function public.delete_gift(p_id bigint) returns text
language plpgsql security definer set search_path = public as $$
declare v_path text;
begin
  if not public.is_owner() then
    raise exception 'No autorizado' using errcode = '42501';
  end if;
  delete from public.gifts where id = p_id returning media_path into v_path;
  return v_path;
end $$;

revoke all on function public.delete_gift(bigint) from public, anon;
grant execute on function public.delete_gift(bigint) to authenticated;

-- ---------------------------------------------------------------------
-- Almacenamiento de fotos / GIFs / videos (máx. 5 MB cada uno)
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('gift-media', 'gift-media', true, 5242880,
        array['image/jpeg','image/png','image/gif','image/webp','video/mp4','video/webm'])
on conflict (id) do update
  set public = true, file_size_limit = 5242880,
      allowed_mime_types = array['image/jpeg','image/png','image/gif','image/webp','video/mp4','video/webm'];

drop policy if exists "gift upload" on storage.objects;
create policy "gift upload" on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'gift-media');

drop policy if exists "gift owner delete" on storage.objects;
create policy "gift owner delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'gift-media' and public.is_owner());
