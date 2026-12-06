import { iniciarSesion, cerrarSesion, alCambiarSesion } from './auth.js';
import { listarVentas, obtenerVenta } from './ventas.js';

const pantallaLogin = document.getElementById('pantalla-login');
const pantallaApp   = document.getElementById('pantalla-app');
const errorLogin    = document.getElementById('error-login');

// Mostrar una pantalla u otra según haya sesión
alCambiarSesion((sesion) => {
  pantallaLogin.hidden = !!sesion;
  pantallaApp.hidden   = !sesion;
  if (sesion) setTimeout(cargarVentas, 0);
});

// Al enviar el formulario de login
document.getElementById('form-login').addEventListener('submit', async (e) => {
  e.preventDefault();               // evita que la página se recargue
  errorLogin.textContent = '';
  const correo = document.getElementById('correo').value;
  const clave  = document.getElementById('clave').value;
  try {
    await iniciarSesion(correo, clave);
  } catch (err) {
    errorLogin.textContent = err.message;
  }
});

document.getElementById('btn-salir').addEventListener('click', cerrarSesion);
// ---------- Lista de ventas ----------
const tabla    = document.getElementById('tabla-ventas');
const resumen  = document.getElementById('resumen');
const buscador = document.getElementById('buscador');
const detalle  = document.getElementById('detalle');
const detalleContenido = document.getElementById('detalle-contenido');

const soles = (n) => 'S/ ' + Number(n).toFixed(2);
const fecha = (f) => new Date(f).toLocaleString('es-PE', { dateStyle: 'short', timeStyle: 'short' });

async function cargarVentas() {
  resumen.textContent = 'Cargando...';
  try {
    const ventas = await listarVentas(buscador.value);

    tabla.replaceChildren();               // vacía la tabla
    for (const v of ventas) {
      const fila = document.createElement('tr');
      for (const valor of [fecha(v.fecha_hora), v.nombre, v.boletos_total, soles(v.monto_total), v.estado_validacion]) {
        const celda = document.createElement('td');
        celda.textContent = valor;
        fila.append(celda);
      }
      fila.addEventListener('click', () => verDetalle(v.id));
      tabla.append(fila);
    }

    const total   = ventas.reduce((suma, v) => suma + Number(v.monto_total), 0);
    const boletos = ventas.reduce((suma, v) => suma + v.boletos_total, 0);
    resumen.textContent = `${ventas.length} ventas · ${boletos} boletos · ${soles(total)}`;
  } catch (err) {
    resumen.textContent = 'Error al cargar: ' + err.message;
  }
}

// Buscar mientras escribes (espera 300 ms a que termines de teclear)
let espera;
buscador.addEventListener('input', () => {
  clearTimeout(espera);
  espera = setTimeout(cargarVentas, 300);
});

// ---------- Detalle de una venta ----------
async function verDetalle(id) {
  const v = await obtenerVenta(id);
  const datos = [
    ['Transacción', v.id],
    ['Fecha', fecha(v.fecha_hora)],
    ['Nombre', v.nombre],
    ['DNI', v.dni ?? '—'],
    ['Teléfono', v.telefono ?? '—'],
    ['Promoción', v.promocion ?? '—'],
    ['Pagados / total', `${v.boletos_pagados} / ${v.boletos_total}`],
    ['Monto', soles(v.monto_total)],
    ['Método', v.metodo_pago ?? '—'],
    ['Canal', v.canal_venta ?? '—'],
    ['Estado', v.estado_validacion],
    ['Boletos', v.boletos.map((n) => String(n).padStart(5, '0')).join(', ')],
  ];

  detalleContenido.replaceChildren();
  for (const [etiqueta, valor] of datos) {
    const p = document.createElement('p');
    const strong = document.createElement('strong');
    strong.textContent = etiqueta + ': ';
    p.append(strong, String(valor));
    detalleContenido.append(p);
  }
  detalle.showModal();
}

document.getElementById('btn-cerrar-detalle').addEventListener('click', () => detalle.close());