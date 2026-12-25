// ============================================================================
// EXPENSEY - Supabase Edge Function: generate-recurring-expenses
// Can be called by an active Admin from Flutter OR via scheduled cron using
// the service role key / cron secret.
// ============================================================================

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.4';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const supabaseServiceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!supabaseUrl || !supabaseServiceRoleKey) {
      return jsonResponse({ error: 'Server configuration missing' }, 500);
    }

    const adminClient = createClient(supabaseUrl, supabaseServiceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const authHeader = req.headers.get('Authorization');
    if (!authHeader?.startsWith('Bearer ')) {
      return jsonResponse({ error: 'Missing Authorization header' }, 401);
    }
    const token = authHeader.replace('Bearer ', '').trim();

    // Allow service-role cron calls OR authenticated active Admin calls
    if (token !== supabaseServiceRoleKey) {
      const { data: userData, error: authErr } = await adminClient.auth.getUser(token);
      if (authErr || !userData?.user) {
        return jsonResponse({ error: 'Unauthorized' }, 401);
      }
      const { data: prof } = await adminClient
        .from('profiles')
        .select('role, is_active, is_deleted')
        .eq('id', userData.user.id)
        .single();

      if (!prof || prof.role !== 'admin' || !prof.is_active || prof.is_deleted) {
        return jsonResponse({ error: 'Forbidden: Admin access required' }, 403);
      }
    }

    let asOfDate = new Date().toISOString().slice(0, 10);
    try {
      const body = await req.json();
      if (typeof body?.as_of === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(body.as_of)) {
        asOfDate = body.as_of;
      }
    } catch {
      // Optional JSON body
    }

    const { data, error } = await adminClient.rpc('generate_due_recurring_expenses', {
      p_as_of: asOfDate,
    });

    if (error) {
      return jsonResponse({ error: error.message }, 400);
    }

    return jsonResponse({ success: true, generated_count: data ?? 0, as_of: asOfDate });
  } catch (err) {
    const message = err instanceof Error ? err.message : 'Unexpected server error';
    return jsonResponse({ error: message }, 500);
  }
});
