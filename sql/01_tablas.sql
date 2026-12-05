-- 1. Campañas (SRT-01 y las que vengan)
create table campanas (
  id           text primary key,          -- 'SRT-01'
  nombre       text not null,
  fecha_sorteo date
);

insert into campanas (id, nombre, fecha_sorteo)
values ('SRT-01', 'Dinámica SRT-01', '2026-12-13');

-- 2. Ventas (una fila por transacción)
create table ventas (
  id                text primary key,                       -- id transacción
  fecha_hora        timestamptz not null default now(),
  campana_id        text not null references campanas(id),  -- conecta con campanas
  nombre            text not null,
  dni               text,
  telefono          text,
  boletos_pagados   int  not null check (boletos_pagados > 0),
  boletos_total     int  not null,
  promocion         text,
  monto_total       numeric(10,2) not null check (monto_total >= 0),
  metodo_pago       text,
  comision          numeric(10,2) not null default 0 check (comision >= 0),
  ingreso_neto      numeric(10,2) not null,
  estado_validacion text not null default 'pendiente'
                    check (estado_validacion in ('confirmado','pendiente','observado')),
  url_captura       text,
  estado_pdf        text,
  fecha_pdf         timestamptz,
  url_pdf           text,
  canal_venta       text,

  -- reglas entre columnas
  constraint total_no_menor_que_pagados check (boletos_total >= boletos_pagados),
  constraint neto_cuadra check (ingreso_neto = monto_total - comision)
);

-- 3. Boletos (una fila por número)
create table boletos (
  id         bigint generated always as identity primary key,
  campana_id text not null references campanas(id),
  numero     int  not null check (numero > 0),
  venta_id   text not null references ventas(id) on delete cascade,
  constraint numero_unico_por_campana unique (campana_id, numero)
);