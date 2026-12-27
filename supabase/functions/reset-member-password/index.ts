import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Client-Info, Apikey",
};

function respond(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function generateTemporaryPassword(): string {
  return Array.from(
    crypto.getRandomValues(new Uint8Array(20)),
    (byte) => byte.toString(16).padStart(2, "0"),
  ).join("");
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 200, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ ok: false, error: "Method not allowed" }), {
      status: 405,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const authHeader = req.headers.get("Authorization") ?? "";
    const tokenMatch = authHeader.match(/^Bearer\s+([^\s]+)$/i);
    const token = tokenMatch?.[1] ?? "";
    if (!token || token === Deno.env.get("SUPABASE_ANON_KEY")) {
      return respond(401, { ok: false, error: "Not authorized" });
    }

    const { data: userData, error: userError } = await admin.auth.getUser(token);
    if (userError || !userData.user) {
      return respond(401, { ok: false, error: "Invalid session" });
    }

    const { data: caller, error: callerError } = await admin
      .from("profiles")
      .select("role, status")
      .eq("id", userData.user.id)
      .maybeSingle();
    if (callerError) {
      console.error("admin profile lookup failed", callerError.message);
      return respond(500, { ok: false, error: "Could not verify admin access" });
    }
    if (!caller || caller.role !== "admin" || caller.status !== "active") {
      return respond(403, { ok: false, error: "Not authorized" });
    }

    let body: Record<string, unknown>;
    try {
      const rawBody = await req.text();
      if (new TextEncoder().encode(rawBody).byteLength > 4_096) {
        return respond(413, { ok: false, error: "Request body is too large" });
      }
      const parsed: unknown = JSON.parse(rawBody);
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
        return respond(400, { ok: false, error: "Invalid request body" });
      }
      body = parsed as Record<string, unknown>;
    } catch {
      return respond(400, { ok: false, error: "Invalid request body" });
    }

    const memberId = typeof body.member_id === "string" ? body.member_id.trim() : "";
    if (!memberId) {
      return respond(400, { ok: false, error: "Member ID is required" });
    }
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(memberId)) {
      return respond(400, { ok: false, error: "Member ID is invalid" });
    }

    const { data: member, error: memberError } = await admin
      .from("profiles")
      .select("id, role")
      .eq("id", memberId)
      .maybeSingle();
    if (memberError) {
      console.error("member profile lookup failed", memberError.message);
      return respond(500, { ok: false, error: "Could not verify the member account" });
    }
    if (!member || member.role !== "member") {
      return respond(404, { ok: false, error: "Member account not found" });
    }

    const password = generateTemporaryPassword();
    const { error: resetError } = await admin.auth.admin.updateUserById(memberId, { password });
    if (resetError) {
      console.error("member password reset failed", resetError.message);
      return respond(500, { ok: false, error: "Could not reset the member password" });
    }

    return respond(200, { ok: true, password });
  } catch (err) {
    console.error("reset-member-password error", err instanceof Error ? err.message : err);
    return respond(500, { ok: false, error: "Something went wrong. Please try again." });
  }
});
