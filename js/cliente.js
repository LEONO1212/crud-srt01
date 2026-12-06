import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm';

const SUPABASE_URL = 'https://tfnsuqnlwniixubmzikt.supabase.co';
const SUPABASE_KEY = 'sb_publishable_QnDLkqLEdUfoX6EDBfSFOQ_bOMiBzI7';

export const supabase = createClient(SUPABASE_URL, SUPABASE_KEY);