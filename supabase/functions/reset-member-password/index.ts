import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Client-Info, Apikey",
};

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
    const token = authHeader.replace("Bearer ", "");
    if (!token || token === Deno.env.get("SUPABASE_ANON_KEY")) {
      return new Response(JSON.stringify({ ok: false, error: "Not authorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { data: userData, error: userError } = await admin.auth.getUser(token);
    if (userError || !userData.user) {
      return new Response(JSON.stringify({ ok: false, error: "Invalid session" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { data: caller, error: callerError } = await admin
      .from("profiles")
      .select("role, status")
      .eq("id", userData.user.id)
      .maybeSingle();
    if (callerError) {
      console.error("admin profile lookup failed", callerError.message);
      return new Response(JSON.stringify({ ok: false, error: "Could not verify admin access" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (!caller || caller.role !== "admin" || caller.status !== "active") {
      return new Response(JSON.stringify({ ok: false, error: "Not authorized" }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json();
    const memberId = typeof body.member_id === "string" ? body.member_id.trim() : "";
    if (!memberId) {
      return new Response(JSON.stringify({ ok: false, error: "Member ID is required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { data: member, error: memberError } = await admin
      .from("profiles")
      .select("id, role")
      .eq("id", memberId)
      .maybeSingle();
    if (memberError) {
      console.error("member profile lookup failed", memberError.message);
      return new Response(JSON.stringify({ ok: false, error: "Could not verify the member account" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (!member || member.role !== "member") {
      return new Response(JSON.stringify({ ok: false, error: "Member account not found" }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const password = generateTemporaryPassword();
    const { error: resetError } = await admin.auth.admin.updateUserById(memberId, { password });
    if (resetError) {
      console.error("member password reset failed", resetError.message);
      return new Response(JSON.stringify({ ok: false, error: "Could not reset the member password" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify({ ok: true, password }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    console.error("reset-member-password error", err instanceof Error ? err.message : err);
    return new Response(JSON.stringify({ ok: false, error: "Something went wrong. Please try again." }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
