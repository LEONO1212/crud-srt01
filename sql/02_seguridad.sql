-- 1. Activar Row Level Security en las 3 tablas
alter table campanas enable row level security;
alter table ventas   enable row level security;
alter table boletos  enable row level security;

-- 2. Reglas: solo usuarios con sesión iniciada pueden leer y escribir
drop policy if exists "solo_autenticados" on campanas;
create policy "solo_autenticados" on campanas
  for all to authenticated using (true) with check (true);

drop policy if exists "solo_autenticados" on ventas;
create policy "solo_autenticados" on ventas
  for all to authenticated using (true) with check (true);

drop policy if exists "solo_autenticados" on boletos;
create policy "solo_autenticados" on boletos
  for all to authenticated using (true) with check (true);

-- 3. Permisos: solo el rol authenticated puede usar las tablas (anon no tiene ninguno)
grant select, insert, update, delete on campanas, ventas, boletos to authenticated;