// DomVibe — création d'une session de paiement Verotel FlexPay.
//
// DÉSACTIVÉ PAR DÉFAUT : tant que VEROTEL_ENABLED n'est pas exactement
// "true" dans les secrets Supabase Edge Functions, cette fonction
// refuse toute demande. Aucun secret ne doit être placé dans ce fichier,
// dans GitHub, dans le navigateur ou dans le clavardage.
//
// Secrets serveur attendus seulement après approbation Verotel :
// VEROTEL_ENABLED, VEROTEL_SHOP_ID, VEROTEL_SIGNATURE_KEY,
// VEROTEL_HOST (optionnel : secure.verotel.com par défaut,
// secure.billing.creditcard ou secure.gaycharge.com selon la marque
// confirmée par Verotel).
//
// FlexPay v4 : redirection GET /startorder signée SHA-256
// (clé de signature, puis paramètres par ordre alphabétique joints
// par :nom=valeur; email exclu — on n'envoie aucun courriel).

const ALLOWED_ORIGIN = "https://enviessecretes.app";
const ALLOWED_HOSTS = new Set([
  "secure.verotel.com",
  "secure.billing.creditcard",
  "secure.gaycharge.com",
]);

function corsHeaders(): HeadersInit {
  return {
    "Access-Control-Allow-Origin": ALLOWED_ORIGIN,
    "Access-Control-Allow-Headers": "authorization, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders(), "Content-Type": "application/json" },
  });
}

function supabasePublishableKey(): string {
  const raw = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  if (raw) {
    try {
      const parsed = JSON.parse(raw);
      if (typeof parsed?.default === "string") return parsed.default;
    } catch {
      // Repli sur l'ancienne variable ci-dessous.
    }
  }
  return Deno.env.get("SUPABASE_ANON_KEY") ?? "";
}

function supabaseSecretKey(): string {
  const raw = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (raw) {
    try {
      const parsed = JSON.parse(raw);
      if (typeof parsed?.default === "string") return parsed.default;
    } catch {
      // Repli sur l'ancienne variable ci-dessous.
    }
  }
  return Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
}

export async function flexPaySignature(
  signatureKey: string,
  params: Record<string, string>,
): Promise<string> {
  const signed = Object.keys(params)
    .filter((name) => name !== "signature" && name !== "email" && params[name] !== "")
    .sort()
    .map((name) => `:${name}=${params[name]}`)
    .join("");
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(signatureKey + signed),
  );
  return [...new Uint8Array(digest)]
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders() });
  }
  if (request.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }
  if (request.headers.get("origin") !== ALLOWED_ORIGIN) {
    return json({ error: "origin_not_allowed" }, 403);
  }
  if (Deno.env.get("VEROTEL_ENABLED") !== "true") {
    return json({
      error: "payment_not_enabled",
      message: "Le paiement Verotel n’est pas encore activé.",
    }, 503);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const publishableKey = supabasePublishableKey();
  const secretKey = supabaseSecretKey();
  const shopId = Deno.env.get("VEROTEL_SHOP_ID") ?? "";
  const signatureKey = Deno.env.get("VEROTEL_SIGNATURE_KEY") ?? "";
  const host = Deno.env.get("VEROTEL_HOST") ?? "secure.verotel.com";

  if (
    !supabaseUrl || !publishableKey || !secretKey ||
    !/^\d+$/.test(shopId) || signatureKey.length < 16 ||
    !ALLOWED_HOSTS.has(host)
  ) {
    return json({ error: "payment_not_configured" }, 503);
  }

  const authorization = request.headers.get("authorization") ?? "";
  if (!authorization.toLowerCase().startsWith("bearer ")) {
    return json({ error: "authentication_required" }, 401);
  }

  const userResponse = await fetch(`${supabaseUrl}/auth/v1/user`, {
    headers: {
      apikey: publishableKey,
      Authorization: authorization,
    },
  });
  if (!userResponse.ok) {
    return json({ error: "authentication_required" }, 401);
  }
  const user = await userResponse.json();
  if (typeof user?.id !== "string") {
    return json({ error: "authentication_required" }, 401);
  }

  const sessionResponse = await fetch(
    `${supabaseUrl}/rest/v1/rpc/create_verotel_checkout_session`,
    {
      method: "POST",
      headers: {
        apikey: secretKey,
        Authorization: `Bearer ${secretKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ p_member_id: user.id }),
    },
  );
  if (!sessionResponse.ok) {
    return json({ error: "checkout_session_failed" }, 503);
  }
  const sessions = await sessionResponse.json();
  const session = Array.isArray(sessions) ? sessions[0] : sessions;
  if (!session?.checkout_session_id) {
    return json({ error: "checkout_session_failed" }, 503);
  }

  // Identifiant opaque seulement : aucun courriel ni pseudo.
  // referenceID doit être unique; la session DomVibe l'est.
  const params: Record<string, string> = {
    version: "4",
    shopID: shopId,
    type: "subscription",
    subscriptionType: "recurring",
    priceAmount: (Number(session.price_cents) / 100).toFixed(2),
    priceCurrency: String(session.currency),
    period: `P${Number(session.period_days)}D`,
    name: "DomVibe Premium",
    referenceID: String(session.checkout_session_id),
    custom1: String(session.checkout_session_id),
    successURL: "https://enviessecretes.app/?paiement=verotel-retour",
    declineURL: "https://enviessecretes.app/?paiement=verotel-refuse",
  };
  params.signature = await flexPaySignature(signatureKey, params);

  const checkoutUrl = new URL(`https://${host}/startorder`);
  for (const [name, value] of Object.entries(params)) {
    checkoutUrl.searchParams.set(name, value);
  }

  return json({
    checkout_url: checkoutUrl.toString(),
    expires_at: session.expires_at,
  });
});
