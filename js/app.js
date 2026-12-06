import { iniciarSesion, cerrarSesion, alCambiarSesion } from './auth.js';

const pantallaLogin = document.getElementById('pantalla-login');
const pantallaApp   = document.getElementById('pantalla-app');
const errorLogin    = document.getElementById('error-login');

// Mostrar una pantalla u otra según haya sesión
alCambiarSesion((sesion) => {
  pantallaLogin.hidden = !!sesion;
  pantallaApp.hidden   = !sesion;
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