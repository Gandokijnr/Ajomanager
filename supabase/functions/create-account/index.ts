import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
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

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.replace("Bearer ", "");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");

    let callerId: string | null = null;
    if (token && token !== anonKey) {
      const { data: userData, error: userError } = await admin.auth.getUser(token);
      if (userError || !userData?.user) {
        return new Response(JSON.stringify({ ok: false, error: "Invalid session" }), {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      callerId = userData.user.id;
    }

    // First-run setup: only allowed while no admin exists.
    if (!callerId) {
      const { data: existingAdmins, error: adminLookupError } = await admin
        .from("profiles")
        .select("id")
        .eq("role", "admin")
        .limit(1);
      if (adminLookupError) {
        console.error("admin lookup failed", adminLookupError.message);
        return new Response(JSON.stringify({ ok: false, error: "Could not verify admin setup status" }), {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      if (existingAdmins && existingAdmins.length > 0) {
        return new Response(JSON.stringify({ ok: false, error: "An administrator already exists" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    } else {
      // Member creation: caller must be an active admin.
      const { data: caller, error: callerError } = await admin
        .from("profiles")
        .select("role, status")
        .eq("id", callerId)
        .maybeSingle();
      if (callerError || !caller || caller.role !== "admin" || caller.status !== "active") {
        return new Response(JSON.stringify({ ok: false, error: "Not authorized" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    const body = await req.json();
    const fullName = String(body.full_name ?? "").trim();
    const phone = String(body.phone ?? "").trim();
    const email = String(body.email ?? "").trim().toLowerCase();
    const suppliedPassword = body.password ? String(body.password) : null;
    const accountPassword = suppliedPassword ?? generateTemporaryPassword();
    const generatedPassword = suppliedPassword ? null : accountPassword;
    const role = body.role === "admin" ? "admin" : "member";
    const contributionAmount = Number(body.contribution_amount ?? 0);
    const openingBalance = Number(body.opening_balance ?? 0);
    const status = body.status === "inactive" ? "inactive" : "active";

    if (role === "admin") {
      const registrationCode = Deno.env.get("ADMIN_REGISTRATION_CODE");
      if (!registrationCode) {
        console.error("ADMIN_REGISTRATION_CODE is not configured");
        return new Response(JSON.stringify({ ok: false, error: "Admin registration is not configured" }), {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      if (typeof body.invite_code !== "string" || body.invite_code !== registrationCode) {
        return new Response(JSON.stringify({ ok: false, error: "Invalid admin invite code" }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    if (fullName.length < 2) {
      return new Response(JSON.stringify({ ok: false, error: "Full name is required" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (role === "admin" && !email) {
      return new Response(JSON.stringify({ ok: false, error: "Email is required for the administrator" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (role === "admin" && (!suppliedPassword || suppliedPassword.length < 8)) {
      return new Response(JSON.stringify({ ok: false, error: "Password must be at least 8 characters" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (role === "member") {
      if (phone.length < 7) {
        return new Response(JSON.stringify({ ok: false, error: "A phone number is required" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      if (!(contributionAmount > 0)) {
        return new Response(JSON.stringify({ ok: false, error: "Contribution amount must be greater than zero" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
      if (openingBalance < 0) {
        return new Response(JSON.stringify({ ok: false, error: "Opening balance cannot be negative" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    // Members without an email get a generated login email from their phone.
    const loginEmail = email || `${phone.replace(/[^0-9a-zA-Z]/g, "")}@ajo.member`;

    // Create the auth account through the Admin API so the identity record,
    // password hash, and confirmation state are all set correctly.
    const { data: newUser, error: createError } = await admin.auth.admin.createUser({
      email: loginEmail,
      password: accountPassword,
      phone: phone || undefined,
      email_confirm: true,
      phone_confirm: !!phone,
      user_metadata: { full_name: fullName },
      app_metadata: { role },
    });

    if (createError) {
      const msg = createError.message || "";
      let friendly = "Could not create the account";
      if (msg.includes("already") || msg.includes("exists") || msg.includes("duplicate")) {
        friendly = "An account with this email or phone already exists";
      } else if (msg.toLowerCase().includes("password")) {
        friendly = "Password must be at least 6 characters";
      }
      console.error("createUser failed", msg);
      return new Response(JSON.stringify({ ok: false, error: friendly }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (!newUser?.user) {
      return new Response(JSON.stringify({ ok: false, error: "Could not create the account" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const userId = newUser.user.id;

    const profileRow = {
      id: userId,
      full_name: fullName,
      phone,
      email: loginEmail,
      role,
      contribution_amount: role === "member" ? contributionAmount : 0,
      opening_balance: role === "member" ? openingBalance : 0,
      status,
    };

    const { error: profileError } = await admin
      .from("profiles")
      .upsert(profileRow);

    if (profileError) {
      // Do not leave an auth user without a profile.
      await admin.auth.admin.deleteUser(userId);
      console.error("profile upsert failed", profileError.message);
      return new Response(JSON.stringify({ ok: false, error: "Could not save the account profile" }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Opening balance is recorded once, as its own ledger entry.
    if (role === "member" && openingBalance > 0) {
      const { error: openingError } = await admin.from("contributions").insert({
        member_id: userId,
        amount: openingBalance,
        type: "opening",
        note: "Opening balance from previous records",
        created_by: callerId,
      });
      if (openingError) {
        console.error("opening balance insert failed", openingError.message);
      }
    }

    return new Response(
      JSON.stringify({
        ok: true,
        email: loginEmail,
        password: role === "member" ? generatedPassword : null,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err) {
    console.error("create-account error", err instanceof Error ? err.message : err);
    return new Response(JSON.stringify({ ok: false, error: "Something went wrong. Please try again." }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
