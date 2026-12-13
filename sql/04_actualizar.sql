-- =====================================================================
-- 04_actualizar.sql — Traer participantes NUEVOS del Google Sheets
-- Usar cada vez que agregues ventas en Registro_Ingresos.
-- Solo inserta ventas y boletos que todavía no están en Supabase;
-- lo que ya existe no se toca (los cambios se listan en la PARTE 5).
-- Orden: ejecutar por partes. Entre la PARTE 1 y la PARTE 2 se cargan
-- los CSV a mano (Table Editor → Insert → Import data from CSV).
-- =====================================================================


-- PARTE 1: Tablas temporales (copia exacta de las hojas, todo como texto)
create table import_ventas (
  "ID Transacción" text, "Fecha/Hora" text, "ID Campaña" text,
  "Nombre Participante" text, "DNI" text, "Teléfono" text,
  "Boletos Pagados" text, "Total Boletos + Promo" text, "Promoción Aplicada" text,
  "Monto Total (S/)" text, "Método de Pago" text, "Comisión Pasarela/Fee (S/)" text,
  "Ingreso Neto (S/)" text, "Estado de Validación" text, "URL Captura" text,
  "Consentimiento WhatsApp" text, "Mayor de 18 años" text, "Estado WhatsApp" text,
  "Fecha/hora WhatsApp" text, "ID mensaje WhatsApp" text, "Detalle WhatsApp" text,
  "Estado PDF" text, "Fecha PDF" text, "Enlace Comprobante PDF" text, "Canal de venta" text
);

create table import_boletos (
  "N.º boleto" text, "Participante" text, "Tel. (4)" text,
  "DNI (4)" text, "Campaña" text, "Estado" text
);

alter table import_ventas  enable row level security;
alter table import_boletos enable row level security;

-- >>> AQUÍ: descargar de nuevo Registro_Ingresos y Exportar_Tickets como CSV
-- >>>       y cargarlos en import_ventas e import_boletos


-- PARTE 2: Ventas nuevas (las que no existen por ID de transacción)
create table import_nuevas (id text primary key);
alter table import_nuevas enable row level security;

insert into import_nuevas (id)
select distinct trim("ID Transacción")
from import_ventas i
where trim("ID Transacción") <> ''
  and not exists (select 1 from ventas v where v.id = trim(i."ID Transacción"));

-- Cuántas ventas nuevas se van a cargar
select count(*) as ventas_nuevas from import_nuevas;

insert into campanas (id, nombre)
select distinct trim("ID Campaña"), 'Dinámica ' || trim("ID Campaña")
from import_ventas
where trim("ID Transacción") in (select id from import_nuevas)
on conflict (id) do nothing;

insert into ventas (
  id, fecha_hora, campana_id, nombre, dni, telefono,
  boletos_pagados, boletos_total, promocion,
  monto_total, metodo_pago, comision, ingreso_neto,
  estado_validacion, url_captura, estado_pdf, fecha_pdf, url_pdf, canal_venta
)
select
  trim("ID Transacción"),
  to_timestamp("Fecha/Hora", 'DD/MM/YYYY HH24:MI')::timestamp at time zone 'America/Lima',
  trim("ID Campaña"),
  trim("Nombre Participante"),
  nullif(nullif(trim("DNI"), ''), '0'),          -- DNI '0' = sin DNI
  nullif(trim("Teléfono"), ''),
  "Boletos Pagados"::int,
  "Total Boletos + Promo"::int,
  nullif(trim("Promoción Aplicada"), ''),
  replace(replace("Monto Total (S/)", 'S/', ''), ',', '')::numeric,
  nullif(trim("Método de Pago"), ''),
  coalesce(nullif(trim(replace(replace("Comisión Pasarela/Fee (S/)", 'S/', ''), ',', '')), ''), '0')::numeric,
  replace(replace("Ingreso Neto (S/)", 'S/', ''), ',', '')::numeric,
  lower(trim("Estado de Validación")),
  nullif(trim("URL Captura"), ''),
  nullif(trim("Estado PDF"), ''),
  to_timestamp(nullif(trim("Fecha PDF"), ''), 'DD/MM/YYYY HH24:MI')::timestamp at time zone 'America/Lima',
  nullif(trim("Enlace Comprobante PDF"), ''),
  nullif(trim("Canal de venta"), '')
from import_ventas
where trim("ID Transacción") in (select id from import_nuevas);


-- PARTE 3: Cruzar solo los boletos que aún no están en Supabase con las
-- ventas nuevas (nombre + últimos 4 del DNI, en orden de fecha)
with v0 as (
  select id, campana_id, fecha_hora, boletos_total,
         lower(unaccent(regexp_replace(trim(nombre), '\s+', ' ', 'g')))
           || '|' || right(regexp_replace(coalesce(dni, ''), '\D', '', 'g'), 4) as clave
  from ventas
  where id in (select id from import_nuevas)
),
v as (
  select *, sum(boletos_total) over (partition by campana_id, clave order by fecha_hora, id) as hasta
  from v0
),
b0 as (
  select trim(i."Campaña") as campana_id, i."N.º boleto"::int as numero,
         lower(unaccent(regexp_replace(trim(i."Participante"), '\s+', ' ', 'g')))
           || '|' || right(regexp_replace(coalesce(i."DNI (4)", ''), '\D', '', 'g'), 4) as clave
  from import_boletos i
  where not exists (
    select 1 from boletos b
    where b.campana_id = trim(i."Campaña") and b.numero = i."N.º boleto"::int
  )
),
b as (
  select *, row_number() over (partition by campana_id, clave order by numero) as orden
  from b0
)
insert into boletos (campana_id, numero, venta_id)
select b.campana_id, b.numero, v.id
from b
join v on v.campana_id = b.campana_id
      and v.clave = b.clave
      and b.orden >  v.hasta - v.boletos_total
      and b.orden <= v.hasta;


-- PARTE 4: Lista "por revisar" (debe salir vacía)
select 'boleto sin venta' as problema, i."N.º boleto" as dato, i."Participante" as detalle
from import_boletos i
left join boletos b on b.campana_id = trim(i."Campaña") and b.numero = i."N.º boleto"::int
where b.id is null
union all
select 'venta nueva con boletos de más o de menos', v.id,
       v.nombre || ': dice ' || v.boletos_total || ', tiene ' || count(b.id)
from ventas v left join boletos b on b.venta_id = v.id
where v.id in (select id from import_nuevas)
group by v.id, v.nombre, v.boletos_total
having count(b.id) <> v.boletos_total;


-- PARTE 5: Ventas que ya existían y cambiaron en el Sheets (solo informa,
-- no modifica nada: corrígelas desde el CRUD si corresponde)
select v.id, v.nombre,
       v.estado_validacion as estado_supabase, lower(trim(i."Estado de Validación")) as estado_sheets,
       v.monto_total as monto_supabase,
       replace(replace(i."Monto Total (S/)", 'S/', ''), ',', '')::numeric as monto_sheets
from import_ventas i
join ventas v on v.id = trim(i."ID Transacción")
where v.id not in (select id from import_nuevas)
  and (v.estado_validacion <> lower(trim(i."Estado de Validación"))
       or v.monto_total <> replace(replace(i."Monto Total (S/)", 'S/', ''), ',', '')::numeric
       or v.boletos_total <> i."Total Boletos + Promo"::int);


-- PARTE 6: Limpiar DNI de relleno de las ventas nuevas
-- (SOLO después de cruzar los boletos)
update ventas set dni = null
where id in (select id from import_nuevas)
  and (dni ~ '^9+$' or dni = '6669019');


-- PARTE 7: Comprobación final (comparar con los totales del Sheets)
select
  (select count(*) from ventas)                     as ventas,
  (select count(*) from boletos)                    as boletos,
  (select sum(monto_total) from ventas)             as recaudado,
  (select sum(ingreso_neto) from ventas)            as ingreso_neto,
  (select count(*) from ventas v
     where boletos_total <> (select count(*) from boletos b where b.venta_id = v.id)) as ventas_descuadradas;


-- PARTE 8: Borrar tablas temporales
drop table import_nuevas;
drop table import_ventas;
drop table import_boletos;
