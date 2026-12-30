// DomVibe — postback Verotel FlexPay serveur à serveur.
//
// DÉSACTIVÉ PAR DÉFAUT : VEROTEL_ENABLED doit valoir exactement "true"
// dans les secrets Supabase Edge Functions. Aucun secret ne doit être
// placé dans ce fichier, dans GitHub, dans le navigateur ou en
// clavardage.
//
// Sécurité préparée :
// - postback GET signé SHA-256 avec la clé de signature FlexPay
//   (clé, puis paramètres par ordre alphabétique joints par
//   :nom=valeur, signature exclue);
// - shopID exact, type subscription, subscriptionType recurring;
// - événements en liste blanche;
// - prix/devise/période/session revérifiés en SQL;
// - idempotence et payload brut non conservé (empreinte SHA-256);
// - truncatedPAN / CCBrand éventuels ne sont ni conservés ni journalisés;
// - réponse HTTP 200 texte "OK" après traitement, comme l'exige
//   Verotel (sans OK, un remboursement automatique peut suivre).
//
// Avant l'activation réelle, confirmer avec Verotel la version des
// postbacks, les champs exacts, le fuseau des dates nextChargeOn /
// expiresOn et la liste d'adresses IP d'envoi
// (https://www.verotel.com/static/nats/proxy-ips.txt).
// Le retour navigateur successURL ne donne jamais Premium.

const EVENT_TYPES = new Set([
  "initial",
  "rebill",
  "extend",
  "cancel",
  "uncancel",
  "expiry",
  "credit",
  "chargeback",
  "downgrade",
  "upgrade",
]);

function text(body: string, status = 200): Response {
  return new Response(body, {
    status,
    headers: { "Content-Type": "text/plain; charset=utf-8" },
  });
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

function constantTimeEqual(left: string, right: string): boolean {
  const a = new TextEncoder().encode(left);
  const b = new TextEncoder().encode(right);
  let difference = a.length ^ b.length;
  const length = Math.max(a.length, b.length);
  for (let i = 0; i < length; i++) {
    difference |= (a[i] ?? 0) ^ (b[i] ?? 0);
  }
  return difference === 0;
}

async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(value),
  );
  return [...new Uint8Array(digest)]
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

export async function flexPaySignature(
  signatureKey: string,
  params: Record<string, string>,
): Promise<string> {
  const signed = Object.keys(params)
    .filter((name) => name !== "signature" && params[name] !== "")
    .sort()
    .map((name) => `:${name}=${params[name]}`)
    .join("");
  return await sha256Hex(signatureKey + signed);
}

function amountCents(raw: string | null): number | null {
  if (!raw) return null;
  const normalized = raw.replace(",", ".");
  if (!/^\d+(\.\d{1,2})?$/.test(normalized)) return null;
  return Math.round(Number(normalized) * 100);
}

function dateOnlyEndOfDay(raw: string | null): string | null {
  if (!raw) return null;
  if (/^\d{4}-\d{2}-\d{2}$/.test(raw)) {
    const date = new Date(`${raw}T23:59:59.999Z`);
    return Number.isNaN(date.getTime()) ? null : date.toISOString();
  }
  const date = new Date(raw);
  return Number.isNaN(date.getTime()) ? null : date.toISOString();
}

function uuidOrNull(value: string | null): string | null {
  return value &&
      /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
        .test(value)
    ? value
    : null;
}

Deno.serve(async (request) => {
  if (request.method !== "GET") {
    return text("ERROR", 405);
  }
  if (Deno.env.get("VEROTEL_ENABLED") !== "true") {
    return text("ERROR", 503);
  }

  const shopId = Deno.env.get("VEROTEL_SHOP_ID") ?? "";
  const signatureKey = Deno.env.get("VEROTEL_SIGNATURE_KEY") ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const secretKey = supabaseSecretKey();
  if (
    !/^\d+$/.test(shopId) || signatureKey.length < 16 ||
    !supabaseUrl || !secretKey
  ) {
    return text("ERROR", 503);
  }

  // Liste d'IP optionnelle, à remplir depuis la liste officielle
  // Verotel au moment de l'activation. Vide = signature seulement.
  const allowedIps = (Deno.env.get("VEROTEL_POSTBACK_IPS") ?? "")
    .split(",")
    .map((ip) => ip.trim())
    .filter(Boolean);
  if (allowedIps.length > 0) {
    const forwarded = request.headers.get("x-forwarded-for") ?? "";
    const clientIp = forwarded.split(",")[0]?.trim() ?? "";
    if (!allowedIps.includes(clientIp)) {
      return text("ERROR", 401);
    }
  }

  const url = new URL(request.url);
  const params: Record<string, string> = {};
  for (const [name, value] of url.searchParams.entries()) {
    // Un paramètre répété rend la signature ambiguë : refuser.
    if (name in params) return text("ERROR", 400);
    params[name] = value;
  }

  const suppliedSignature = params.signature ?? "";
  if (!/^[0-9a-f]{64}$/i.test(suppliedSignature)) {
    return text("ERROR", 401);
  }
  const expectedSignature = await flexPaySignature(signatureKey, params);
  if (!constantTimeEqual(suppliedSignature.toLowerCase(), expectedSignature)) {
    return text("ERROR", 401);
  }

  const eventType = (params.event ?? "").toLowerCase();
  if (!EVENT_TYPES.has(eventType)) {
    return text("ERROR", 400);
  }
  if (
    params.shopID !== shopId ||
    params.type !== "subscription" ||
    params.subscriptionType !== "recurring" ||
    !/^\d+$/.test(params.saleID ?? "")
  ) {
    return text("ERROR", 401);
  }
  if (
    (eventType === "initial" || eventType === "rebill") &&
    params.period !== undefined &&
    params.period !== "P30D"
  ) {
    return text("ERROR", 400);
  }

  const checkoutSessionId = uuidOrNull(params.referenceID ?? null) ??
    uuidOrNull(params.custom1 ?? null);
  const transactionId = params.transactionID ?? null;
  const amount = amountCents(
    params.priceAmount ?? params.amount ?? null,
  );
  const currencyRaw = params.priceCurrency ?? params.currency ?? null;
  const currency = currencyRaw && /^[A-Za-z]{3}$/.test(currencyRaw)
    ? currencyRaw.toUpperCase()
    : null;
  const periodEnd = dateOnlyEndOfDay(
    params.nextChargeOn ?? params.expiresOn ?? null,
  );

  // Empreinte du payload canonique, sans conserver le payload brut
  // (qui peut contenir truncatedPAN).
  const canonical = Object.keys(params)
    .sort()
    .map((name) => `${name}=${params[name]}`)
    .join("&");
  const payloadHash = await sha256Hex(canonical);
  const eventKey = [
    "verotel",
    eventType,
    params.saleID,
    transactionId ?? "no-transaction",
    payloadHash,
  ].join(":");

  const response = await fetch(
    `${supabaseUrl}/rest/v1/rpc/apply_verotel_postback_event`,
    {
      method: "POST",
      headers: {
        apikey: secretKey,
        Authorization: `Bearer ${secretKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        p_event_key: eventKey,
        p_event_type: eventType,
        p_payload_hash: payloadHash,
        p_event_at: new Date().toISOString(),
        p_checkout_session_id: checkoutSessionId,
        p_provider_subscription_id: params.saleID,
        p_provider_transaction_id: transactionId,
        p_amount_cents: amount,
        p_currency: currency,
        p_period_start: null,
        p_period_end: periodEnd,
        p_subscription_phase: params.subscriptionPhase ?? null,
      }),
    },
  );

  if (!response.ok) {
    // Pas de OK : Verotel réessaiera, puis pourra rembourser une vente
    // initiale non confirmée plutôt que laisser un membre payer sans
    // accès. Le détail interne n'est pas exposé.
    return text("ERROR", 500);
  }

  const rows = await response.json();
  const result = Array.isArray(rows) ? rows[0] : rows;
  if (result?.processing_status === "rejected") {
    return text("ERROR", 400);
  }
  return text("OK", 200);
});
