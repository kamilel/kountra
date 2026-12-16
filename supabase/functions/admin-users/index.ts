// =====================================================================
// Edge Function "admin-users": creates worker logins and changes PINs.
//
// Why a server function: creating or changing a LOGIN needs Supabase's
// secret (service role) key, which must never be inside the phone app.
// This code runs on Supabase's servers, where that key is available.
//
// Every call is checked: the caller must be signed in AND be an active
// admin. The app calls it with:  supabase.functions.invoke('admin-users',
//   body: {action: 'create', username, fullName, pin, role, phone})
//   body: {action: 'set_pin', userId, pin}
//   body: {action: 'set_active', userId, active}
//   body: {action: 'set_username', userId, username}
//
// Logins use a hidden email: <username>@production-tracker.app, and the
// 6-digit PIN as the password. Users only ever see username + PIN.
// =====================================================================
import { createClient } from "npm:@supabase/supabase-js@2";

const EMAIL_DOMAIN = "production-tracker.app";
const USERNAME = /^[a-z0-9][a-z0-9._-]{2,29}$/;
const PIN = /^\d{6}$/;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Errors use the app's rule names, so the app shows its own translated text.
function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
const fail = (status: number, error: string) => reply(status, { error });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors }); // browser pre-check
  if (req.method !== "POST") return fail(405, "unknown");

  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  // 1. Who is calling? (their own token, with their own permissions)
  const caller = createClient(url, anonKey, {
    global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
  });
  const { data: { user } } = await caller.auth.getUser();
  if (!user) return fail(401, "notYourEntry");
  const { data: me } = await caller.from("profiles").select("role, active").eq("id", user.id).single();
  if (!me || me.role !== "admin" || !me.active) return fail(403, "notYourEntry");

  // 2. Act with the server's key (bypasses row security - hence the checks above).
  const admin = createClient(url, serviceKey);
  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return fail(400, "unknown");
  }

  switch (body.action) {
    case "create": {
      const username = String(body.username ?? "").trim().toLowerCase();
      const fullName = String(body.fullName ?? "").trim();
      const pin = String(body.pin ?? "");
      const role = body.role === "admin" ? "admin" : "worker";
      const phone = String(body.phone ?? "").trim();
      if (!USERNAME.test(username)) return fail(400, "usernameInvalid");
      if (fullName.length < 1) return fail(400, "nameRequired");
      if (fullName.length > 60) return fail(400, "nameTooLong");
      if (!PIN.test(pin)) return fail(400, "pinInvalid");

      const created = await admin.auth.admin.createUser({
        email: `${username}@${EMAIL_DOMAIN}`,
        password: pin,
        email_confirm: true, // no confirmation email: the address is not real
      });
      if (created.error || !created.data.user) {
        const taken = /already|exists|registered/i.test(created.error?.message ?? "");
        return fail(taken ? 409 : 500, taken ? "usernameTaken" : "unknown");
      }
      const id = created.data.user.id;
      const profile = await admin.from("profiles").insert({ id, username, full_name: fullName, role, phone });
      if (profile.error) {
        await admin.auth.admin.deleteUser(id); // don't leave a login without a profile
        const taken = profile.error.code === "23505";
        return fail(taken ? 409 : 500, taken ? "usernameTaken" : "unknown");
      }
      return reply(200, { id });
    }

    case "set_pin": {
      const pin = String(body.pin ?? "");
      if (!PIN.test(pin)) return fail(400, "pinInvalid");
      const { error } = await admin.auth.admin.updateUserById(String(body.userId), { password: pin });
      return error ? fail(500, "unknown") : reply(200, { ok: true });
    }

    case "set_active": {
      const userId = String(body.userId);
      if (userId === user.id) return fail(400, "cannotChangeSelf"); // admins can't lock themselves out
      const active = body.active === true;
      // Inactive = can't sign in (banned) and marked inactive in the app.
      const banned = await admin.auth.admin.updateUserById(userId, { ban_duration: active ? "none" : "876000h" });
      if (banned.error) return fail(500, "unknown");
      const { error } = await admin.from("profiles").update({ active }).eq("id", userId);
      return error ? fail(500, "unknown") : reply(200, { ok: true });
    }

    case "set_username": {
      const userId = String(body.userId);
      const username = String(body.username ?? "").trim().toLowerCase();
      if (!USERNAME.test(username)) return fail(400, "usernameInvalid");
      const taken = await admin.from("profiles").select("id").eq("username", username).neq("id", userId);
      if ((taken.data ?? []).length > 0) return fail(409, "usernameTaken");
      const login = await admin.auth.admin.updateUserById(userId, { email: `${username}@${EMAIL_DOMAIN}`, email_confirm: true });
      if (login.error) return fail(500, "unknown");
      const { error } = await admin.from("profiles").update({ username }).eq("id", userId);
      return error ? fail(500, "unknown") : reply(200, { ok: true });
    }

    default:
      return fail(400, "unknown");
  }
});
