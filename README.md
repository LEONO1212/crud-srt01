# CRUD SRT-01

CRUD de ventas y boletos de mis dinámicas con Supabase.

## Cómo traer participantes nuevos del Sheets

1. En Google Sheets: *Archivo → Descargar → CSV* de `Registro_Ingresos` y `Exportar_Tickets`.
2. En Supabase (SQL Editor) ejecuta `sql/04_actualizar.sql` por partes:
   - PARTE 1 crea las tablas temporales; carga ahí los dos CSV.
   - PARTES 2 a 7 insertan solo las ventas y boletos nuevos y muestran qué revisar.
   - PARTE 8 borra las tablas temporales.
3. Las ventas que ya existían no se modifican: si cambiaron en el Sheets, salen en la PARTE 5.
