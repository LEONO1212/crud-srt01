import { supabase } from './cliente.js';

export async function iniciarSesion(correo, clave) {
  const { error } = await supabase.auth.signInWithPassword({ email: correo, password: clave });
  if (error) throw new Error('Correo o contraseña incorrectos');
}

export async function cerrarSesion() {
  await supabase.auth.signOut();
}

export function alCambiarSesion(callback) {
  supabase.auth.onAuthStateChange((_evento, sesion) => callback(sesion));
}