-- =====================================================================
-- 03_importar.sql — Importación de la SRT-01 desde Google Sheets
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

-- >>> AQUÍ: cargar datos/ventas.csv en import_ventas
-- >>>       y datos/boletos.csv en import_boletos


-- PARTE 2: Corrección encontrada al importar
-- TX-26589 tenía ingreso neto S/ 40 con monto S/ 20 (corregido también en Sheets)
update import_ventas
set "Ingreso Neto (S/)" = 'S/ 20.00'
where "ID Transacción" = 'TX-26589';


-- PARTE 3 (5b): Pasar las ventas
insert into campanas (id, nombre)
select distinct trim("ID Campaña"), 'Dinámica ' || trim("ID Campaña")
from import_ventas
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
  nullif(trim("DNI"), ''),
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
from import_ventas;

-- DNI '0' significa "sin DNI": se guarda como null
update ventas set dni = null where dni = '0';


-- PARTE 4 (5c): Cruzar boletos con ventas (nombre + últimos 4 del DNI,
-- repartiendo en orden de fecha si una persona tiene varias compras)
create extension if not exists unaccent;

with v0 as (
  select id, campana_id, fecha_hora, boletos_total,
         lower(unaccent(regexp_replace(trim(nombre), '\s+', ' ', 'g')))
           || '|' || right(regexp_replace(coalesce(dni, ''), '\D', '', 'g'), 4) as clave
  from ventas
),
v as (
  select *, sum(boletos_total) over (partition by campana_id, clave order by fecha_hora, id) as hasta
  from v0
),
b0 as (
  select trim("Campaña") as campana_id, "N.º boleto"::int as numero,
         lower(unaccent(regexp_replace(trim("Participante"), '\s+', ' ', 'g')))
           || '|' || right(regexp_replace(coalesce("DNI (4)", ''), '\D', '', 'g'), 4) as clave
  from import_boletos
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


-- PARTE 5 (5d): Lista "por revisar" (debe salir vacía)
select 'boleto sin venta' as problema, i."N.º boleto" as dato, i."Participante" as detalle
from import_boletos i
left join boletos b on b.campana_id = trim(i."Campaña") and b.numero = i."N.º boleto"::int
where b.id is null
union all
select 'venta con boletos de más o de menos', v.id,
       v.nombre || ': dice ' || v.boletos_total || ', tiene ' || count(b.id)
from ventas v left join boletos b on b.venta_id = v.id
group by v.id, v.nombre, v.boletos_total
having count(b.id) <> v.boletos_total
union all
select 'estado distinto', i."N.º boleto",
       v.id || ': venta ' || v.estado_validacion || ', boleto ' || lower(trim(i."Estado"))
from import_boletos i
join boletos b on b.campana_id = trim(i."Campaña") and b.numero = i."N.º boleto"::int
join ventas v on v.id = b.venta_id
where lower(trim(i."Estado")) <> v.estado_validacion;


-- PARTE 6: Limpiar DNI de relleno (SOLO después de cruzar los boletos)
update ventas set dni = null
where dni ~ '^9+$' or dni = '6669019';


-- PARTE 7 (5e): Comprobación final
select
  (select count(*) from ventas)                     as ventas,
  (select count(*) from boletos)                    as boletos,
  (select sum(monto_total) from ventas)             as recaudado,
  (select sum(ingreso_neto) from ventas)            as ingreso_neto,
  (select count(*) from ventas v
     where boletos_total <> (select count(*) from boletos b where b.venta_id = v.id)) as ventas_descuadradas;


-- PARTE 8 (5f): Listas cerradas
alter table ventas add constraint metodo_valido
  check (metodo_pago in ('Yape','Plin','Efectivo','Transferencia','Cobrado por aliado'));

alter table ventas add constraint canal_valido
  check (canal_venta in ('Vida de Perros','Venta presencial','Formulario online'));


-- PARTE 9 (5g): Borrar tablas temporales
drop table import_ventas;
drop table import_boletos;