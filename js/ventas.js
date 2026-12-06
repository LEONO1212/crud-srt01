import { supabase } from './cliente.js';

const CAMPANA = 'SRT-01';

// Lista de ventas. Si "texto" es un número, busca por N.º de boleto; si no, por nombre.
export async function listarVentas(texto = '') {
  texto = texto.trim();

  let consulta = supabase
    .from('ventas')
    .select('id, fecha_hora, nombre, boletos_total, monto_total, estado_validacion')
    .eq('campana_id', CAMPANA)
    .order('fecha_hora', { ascending: false });

  if (/^\d+$/.test(texto)) {
    const { data: boleto, error } = await supabase
      .from('boletos')
      .select('venta_id')
      .eq('campana_id', CAMPANA)
      .eq('numero', Number(texto))
      .maybeSingle();
    if (error) throw error;
    if (!boleto) return [];
    consulta = consulta.eq('id', boleto.venta_id);
  } else if (texto) {
    consulta = consulta.ilike('nombre', `%${texto}%`);
  }

  const { data, error } = await consulta;
  if (error) throw error;
  return data;
}

// Una venta completa, con sus números de boleto
export async function obtenerVenta(id) {
  const { data, error } = await supabase
    .from('ventas')
    .select('*, boletos(numero)')
    .eq('id', id)
    .single();
  if (error) throw error;
  data.boletos = data.boletos.map((b) => b.numero).sort((a, b) => a - b);
  return data;
}