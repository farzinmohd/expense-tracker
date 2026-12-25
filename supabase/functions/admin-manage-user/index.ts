// ============================================================================
// EXPENSEY - Supabase Edge Function: admin-manage-user
// Handles privileged Auth operations:
//   - create: create a new employee (always role = 'user', @gmail.com only)
//   - update: update employee name, phone, job_title, email (@gmail.com only)
//   - deactivate: disable profile & ban auth user (cannot log in / refresh)
//   - reactivate: enable profile & unban auth user
//   - reset_password: set a new temporary password for employee
//   - soft_delete: preserve historical records & identity, ban auth user, mark deleted
//
// Security:
//   - Never trusts client role metadata.
//   - Verifies caller JWT via Supabase Auth AND confirms caller is active admin
//     in public.profiles using the server-side service role key.
//   - Service role key stays strictly inside Deno environment secrets.
// ============================================================================

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.4';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const GMAIL_REGEX = /^[a-zA-Z0-9._%+-]+@gmail\.com$/i;

function isValidGmail(email: string): boolean {
  return GMAIL_REGEX.test(email.trim());
}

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

  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const supabaseServiceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

    if (!supabaseUrl || !supabaseServiceRoleKey) {
      return jsonResponse({ error: 'Server configuration missing' }, 500);
    }

    const authHeader = req.headers.get('Authorization');
    if (!authHeader?.startsWith('Bearer ')) {
      return jsonResponse({ error: 'Missing Authorization header' }, 401);
    }
    const jwt = authHeader.replace('Bearer ', '').trim();

    // Service client ONLY on the server
    const adminClient = createClient(supabaseUrl, supabaseServiceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    // 1. Verify caller identity from JWT
    const { data: userData, error: authErr } = await adminClient.auth.getUser(jwt);
    if (authErr || !userData?.user) {
      return jsonResponse({ error: 'Invalid or expired session' }, 401);
    }
    const callerId = userData.user.id;

    // 2. Verify caller is an ACTIVE, NON-DELETED ADMIN in public.profiles
    const { data: callerProfile, error: profErr } = await adminClient
      .from('profiles')
      .select('id, role, is_active, is_deleted')
      .eq('id', callerId)
      .single();

    if (profErr) {
      return jsonResponse({ error: `Profile lookup failed: ${profErr.message}` }, 500);
    }
    if (
      !callerProfile ||
      callerProfile.role !== 'admin' ||
      !callerProfile.is_active ||
      callerProfile.is_deleted
    ) {
      return jsonResponse({ error: 'Forbidden: Admin access required' }, 403);
    }

    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return jsonResponse({ error: 'Invalid JSON request body' }, 400);
    }

    const action = String(body.action ?? '').trim();

    // ------------------------------------------------------------------------
    // ACTION: create (always role = 'user', @gmail.com only)
    // ------------------------------------------------------------------------
    if (action === 'create') {
      const fullName = String(body.full_name ?? '').trim();
      const email = String(body.email ?? '').trim().toLowerCase();
      const password = String(body.password ?? '');
      const phone = body.phone ? String(body.phone).trim() : null;
      const jobTitle = body.job_title ? String(body.job_title).trim() : null;

      if (fullName.length < 2) {
        return jsonResponse({ error: 'Full name must be at least 2 characters' }, 400);
      }
      if (!isValidGmail(email)) {
        return jsonResponse({ error: 'Only valid @gmail.com email addresses are allowed' }, 400);
      }
      if (password.length < 8) {
        return jsonResponse({ error: 'Temporary password must be at least 8 characters' }, 400);
      }

      const { data: created, error: createErr } = await adminClient.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: { full_name: fullName },
      });

      if (createErr || !created.user) {
        return jsonResponse({ error: createErr?.message ?? 'Failed to create user' }, 400);
      }

      // Ensure profile is populated with role = 'user' (never 'admin' from client)
      const { error: upsertErr } = await adminClient.from('profiles').upsert({
        id: created.user.id,
        full_name: fullName,
        email,
        phone,
        job_title: jobTitle,
        role: 'user',
        is_active: true,
        is_deleted: false,
      });

      if (upsertErr) {
        // Roll back newly created auth user so retries with this email are not blocked
        await adminClient.auth.admin.deleteUser(created.user.id);
        return jsonResponse({ error: upsertErr.message }, 400);
      }

      return jsonResponse({
        success: true,
        user: { id: created.user.id, full_name: fullName, email, role: 'user', is_active: true },
      }, 201);
    }

    // All remaining actions require a target user_id
    const targetUserId = String(body.user_id ?? '').trim();
    if (!targetUserId) {
      return jsonResponse({ error: 'user_id is required' }, 400);
    }

    const { data: targetProfile, error: targetErr } = await adminClient
      .from('profiles')
      .select('id, role, email, full_name, is_active, is_deleted')
      .eq('id', targetUserId)
      .single();

    if (targetErr || !targetProfile) {
      return jsonResponse({ error: 'Employee profile not found' }, 404);
    }

    // Prevent admin from accidentally locking/deleting themselves
    if (
      targetUserId === callerId &&
      ['deactivate', 'soft_delete'].includes(action)
    ) {
      return jsonResponse({ error: 'You cannot deactivate or delete your own admin account' }, 400);
    }

    // ------------------------------------------------------------------------
    // ACTION: update
    // ------------------------------------------------------------------------
    if (action === 'update') {
      if (targetProfile.is_deleted) {
        return jsonResponse({ error: 'Cannot update a deleted employee record' }, 400);
      }

      const updates: Record<string, unknown> = {};
      if (body.full_name !== undefined) {
        const name = String(body.full_name ?? '').trim();
        if (name.length < 2) {
          return jsonResponse({ error: 'Full name must be at least 2 characters' }, 400);
        }
        updates.full_name = name;
      }
      if (body.phone !== undefined) {
        updates.phone = body.phone ? String(body.phone).trim() : null;
      }
      if (body.job_title !== undefined) {
        updates.job_title = body.job_title ? String(body.job_title).trim() : null;
      }
      if (body.email !== undefined) {
        const nextEmail = String(body.email ?? '').trim().toLowerCase();
        if (!isValidGmail(nextEmail)) {
          return jsonResponse({ error: 'Only valid @gmail.com email addresses are allowed' }, 400);
        }
        if (nextEmail !== targetProfile.email.toLowerCase()) {
          const { error: emailErr } = await adminClient.auth.admin.updateUserById(targetUserId, {
            email: nextEmail,
            email_confirm: true,
          });
          if (emailErr) return jsonResponse({ error: emailErr.message }, 400);
          updates.email = nextEmail;
        }
      }

      if (Object.keys(updates).length === 0) {
        return jsonResponse({ error: 'No valid fields to update' }, 400);
      }

      const { data: updated, error: updErr } = await adminClient
        .from('profiles')
        .update(updates)
        .eq('id', targetUserId)
        .select()
        .single();

      if (updErr) return jsonResponse({ error: updErr.message }, 400);
      return jsonResponse({ success: true, user: updated });
    }

    // ------------------------------------------------------------------------
    // ACTION: deactivate
    // ------------------------------------------------------------------------
    if (action === 'deactivate') {
      if (targetProfile.is_deleted) {
        return jsonResponse({ error: 'Cannot deactivate a deleted employee record' }, 400);
      }

      const { error: banErr } = await adminClient.auth.admin.updateUserById(targetUserId, {
        ban_duration: '876600h', // ~100 years
      });
      if (banErr) return jsonResponse({ error: banErr.message }, 400);

      const { error: updErr } = await adminClient
        .from('profiles')
        .update({ is_active: false })
        .eq('id', targetUserId);
      if (updErr) return jsonResponse({ error: updErr.message }, 400);

      return jsonResponse({ success: true });
    }

    // ------------------------------------------------------------------------
    // ACTION: reactivate
    // ------------------------------------------------------------------------
    if (action === 'reactivate') {
      if (targetProfile.is_deleted) {
        return jsonResponse({ error: 'Cannot reactivate a deleted employee record' }, 400);
      }
      const { error: unbanErr } = await adminClient.auth.admin.updateUserById(targetUserId, {
        ban_duration: 'none',
      });
      if (unbanErr) return jsonResponse({ error: unbanErr.message }, 400);

      const { error: updErr } = await adminClient
        .from('profiles')
        .update({ is_active: true })
        .eq('id', targetUserId);
      if (updErr) return jsonResponse({ error: updErr.message }, 400);

      return jsonResponse({ success: true });
    }

    // ------------------------------------------------------------------------
    // ACTION: reset_password
    // ------------------------------------------------------------------------
    if (action === 'reset_password') {
      if (targetProfile.is_deleted) {
        return jsonResponse({ error: 'Cannot reset password for a deleted employee record' }, 400);
      }

      const newPassword = String(body.password ?? '');
      if (newPassword.length < 8) {
        return jsonResponse({ error: 'Password must be at least 8 characters' }, 400);
      }
      const { error: pwdErr } = await adminClient.auth.admin.updateUserById(targetUserId, {
        password: newPassword,
      });
      if (pwdErr) return jsonResponse({ error: pwdErr.message }, 400);
      return jsonResponse({ success: true });
    }

    // ------------------------------------------------------------------------
    // ACTION: soft_delete (preserves historical expenses & identity!)
    // ------------------------------------------------------------------------
    if (action === 'soft_delete') {
      if (targetProfile.is_deleted) {
        return jsonResponse({ error: 'Employee is already deleted' }, 400);
      }

      // Ban auth login permanently so deleted employee cannot access the app
      const { error: banErr } = await adminClient.auth.admin.updateUserById(targetUserId, {
        ban_duration: '876600h',
      });
      if (banErr) return jsonResponse({ error: banErr.message }, 400);

      // Keep full_name untouched for historical attribution; mark deleted + inactive
      const { error: updErr } = await adminClient
        .from('profiles')
        .update({ is_active: false, is_deleted: true })
        .eq('id', targetUserId);
      if (updErr) return jsonResponse({ error: updErr.message }, 400);

      return jsonResponse({ success: true });
    }

    return jsonResponse({ error: `Unknown action: ${action}` }, 400);
  } catch (err) {
    const message = err instanceof Error ? err.message : 'Unexpected server error';
    return jsonResponse({ error: message }, 500);
  }
});
