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

function sanitizeName(value: unknown): string {
  if (typeof value !== "string") return "";
  return value.normalize("NFKC")
    .replace(/[\u0000-\u001F\u007F-\u009F]/g, "")
    .replace(/\s+/g, " ")
    .trim();
}

function normalizeEmail(value: unknown): string {
  return typeof value === "string" ? value.trim().toLowerCase() : "";
}

function isValidEmail(value: string): boolean {
  return value.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
}

function sanitizePhone(value: unknown): string {
  if (typeof value !== "string") return "";
  return value.normalize("NFKC").replace(/[\u0000-\u001F\u007F-\u009F]/g, "").trim();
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
  if (req.method !== "POST") return respond(405, { ok: false, error: "Method not allowed" });

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const authHeader = req.headers.get("Authorization") ?? "";
    const tokenMatch = authHeader.match(/^Bearer\s+([^\s]+)$/i);
    const token = tokenMatch?.[1] ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");

    if (authHeader && !token) {
      return respond(401, { ok: false, error: "Invalid session" });
    }

    let callerId: string | null = null;
    if (token && token !== anonKey) {
      const { data: userData, error: userError } = await admin.auth.getUser(token);
      if (userError || !userData?.user) {
        return respond(401, { ok: false, error: "Invalid session" });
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
        return respond(500, { ok: false, error: "Could not verify admin setup status" });
      }
      if (existingAdmins && existingAdmins.length > 0) {
        return respond(403, { ok: false, error: "An administrator already exists" });
      }
    } else {
      // Member creation: caller must be an active admin.
      const { data: caller, error: callerError } = await admin
        .from("profiles")
        .select("role, status")
        .eq("id", callerId)
        .maybeSingle();
      if (callerError || !caller || caller.role !== "admin" || caller.status !== "active") {
        return respond(403, { ok: false, error: "Not authorized" });
      }
    }

    let body: Record<string, unknown>;
    try {
      const rawBody = await req.text();
      if (new TextEncoder().encode(rawBody).byteLength > 16_384) {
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

    const fullName = sanitizeName(body.full_name);
    const phone = sanitizePhone(body.phone);
    const email = normalizeEmail(body.email);
    const suppliedPassword = typeof body.password === "string" && body.password.length > 0
      ? body.password
      : null;
    const accountPassword = suppliedPassword ?? generateTemporaryPassword();
    const generatedPassword = suppliedPassword ? null : accountPassword;
    if (body.role !== undefined && body.role !== "admin" && body.role !== "member") {
      return respond(400, { ok: false, error: "Invalid account role" });
    }
    const role = body.role === "admin" ? "admin" : "member";
    const contributionAmount = body.contribution_amount === undefined ? 0 : Number(body.contribution_amount);
    const openingBalance = body.opening_balance === undefined ? 0 : Number(body.opening_balance);
    if (!Number.isFinite(contributionAmount) || !Number.isFinite(openingBalance)) {
      return respond(400, { ok: false, error: "Contribution values must be valid numbers" });
    }
    if (body.status !== undefined && body.status !== "active" && body.status !== "inactive") {
      return respond(400, { ok: false, error: "Invalid account status" });
    }
    const status = body.status === "inactive" ? "inactive" : "active";

    // Bootstrap access must create the first administrator only. Never allow
    // an unauthenticated caller to create a member account during first setup.
    if (!callerId && role !== "admin") {
      return respond(403, { ok: false, error: "An active administrator is required to create members" });
    }

    if (role === "admin") {
      const registrationCode = Deno.env.get("ADMIN_REGISTRATION_CODE");
      if (!registrationCode) {
        console.error("ADMIN_REGISTRATION_CODE is not configured");
        return respond(500, { ok: false, error: "Admin registration is not configured" });
      }
      if (typeof body.invite_code !== "string" || body.invite_code !== registrationCode) {
        return respond(403, { ok: false, error: "Invalid admin invite code" });
      }
    }

    if (fullName.length < 2 || fullName.length > 120) {
      return respond(400, { ok: false, error: "Full name must be between 2 and 120 characters" });
    }
    if (email && !isValidEmail(email)) {
      return respond(400, { ok: false, error: "Enter a valid email address" });
    }
    if (role === "admin" && !email) {
      return respond(400, { ok: false, error: "Email is required for the administrator" });
    }
    if (role === "admin" && (!suppliedPassword || suppliedPassword.length < 8 || suppliedPassword.length > 128)) {
      return respond(400, { ok: false, error: "Password must be between 8 and 128 characters" });
    }
    if (role === "member" && suppliedPassword &&
      (suppliedPassword.length < 8 || suppliedPassword.length > 128 || !/\S/.test(suppliedPassword))) {
      return respond(400, { ok: false, error: "Password must be between 8 and 128 characters" });
    }
    if (role === "member") {
      const phoneDigits = phone.replace(/\D/g, "");
      if (!/^\+?[0-9\s().-]+$/.test(phone) || phoneDigits.length < 7 || phoneDigits.length > 15) {
        return respond(400, { ok: false, error: "Enter a valid phone number" });
      }
      if (!(contributionAmount > 0)) {
        return respond(400, { ok: false, error: "Contribution amount must be greater than zero" });
      }
      if (openingBalance < 0) {
        return respond(400, { ok: false, error: "Opening balance cannot be negative" });
      }
    }

    if (role === "admin" && phone) {
      const phoneDigits = phone.replace(/\D/g, "");
      if (!/^\+?[0-9\s().-]+$/.test(phone) || phoneDigits.length < 7 || phoneDigits.length > 15) {
        return respond(400, { ok: false, error: "Enter a valid phone number" });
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
      const normalizedMessage = msg.toLowerCase();
      let friendly = "Could not create the account";
      if (normalizedMessage.includes("already") || normalizedMessage.includes("exists") || normalizedMessage.includes("duplicate")) {
        friendly = "An account with this email or phone already exists";
      } else if (normalizedMessage.includes("password")) {
        friendly = "Password does not meet the account security requirements";
      } else if (normalizedMessage.includes("email")) {
        friendly = "The email address cannot be used for this account";
      } else if (normalizedMessage.includes("phone")) {
        friendly = "The phone number cannot be used for this account";
      } else if (normalizedMessage.includes("rate") || normalizedMessage.includes("limit")) {
        friendly = "Account creation is temporarily limited. Please try again later";
      } else if (normalizedMessage.includes("database")) {
        friendly = "Supabase could not save the auth account. Check the Edge Function logs";
      }
      console.error("createUser failed", msg);
      return respond(400, { ok: false, error: friendly });
    }

    if (!newUser?.user) {
      return respond(500, { ok: false, error: "Could not create the account" });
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
      return respond(500, { ok: false, error: "Could not save the account profile" });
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

    return respond(200, {
      ok: true,
      email: loginEmail,
      password: role === "member" ? generatedPassword : null,
    });
  } catch (err) {
    console.error("create-account error", err instanceof Error ? err.message : err);
    return respond(500, { ok: false, error: "Something went wrong. Please try again." });
  }
});
