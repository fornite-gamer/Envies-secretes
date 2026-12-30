// DomVibe — webhook CCBill serveur à serveur.
//
// DÉSACTIVÉ PAR DÉFAUT : CCBILL_ENABLED doit valoir exactement "true"
// dans les secrets Supabase Edge Functions. Aucun secret ne doit être
// placé dans ce fichier, dans GitHub, dans le navigateur ou en clavardage.
//
// Sécurité préparée :
// - secret webhook aléatoire dans l'en-tête x-domvibe-webhook-secret
//   ou, si CCBill ne peut pas envoyer d'en-tête, dans ?secret=... de
//   l'URL configurée chez CCBill;
// - compte et sous-compte CCBill exacts;
// - types d'événements en liste blanche;
// - prix/devise/session revérifiés en SQL;
// - idempotence et payload brut non conservé (empreinte SHA-256 seulement).
//
// Avant l'activation réelle, confirmer avec CCBill la version des
// événements, les noms exacts des champs, responseDigest/DataLink et
// les adresses IP d'envoi. Ne pas activer seulement sur la foi du
// retour navigateur Approval URL : il ne donne jamais Premium.

const EVENT_TYPES = new Set([
  "NewSaleSuccess",
  "NewSaleFailure",
  "RenewalSuccess",
  "RenewalFailure",
  "Cancellation",
  "Expiration",
  "Refund",
  "Chargeback",
  "Void",
  "Return",
]);

const CURRENCY_BY_CODE: Record<string, string> = {
  "036": "AUD",
  "124": "CAD",
  "392": "JPY",
  "826": "GBP",
  "840": "USD",
  "978": "EUR",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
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

function textField(
  data: Record<string, unknown>,
  names: string[],
): string | null {
  for (const name of names) {
    const value = data[name];
    if (typeof value === "string" && value.trim()) return value.trim();
    if (typeof value === "number" && Number.isFinite(value)) {
      return String(value);
    }
  }
  return null;
}

function amountCents(data: Record<string, unknown>): number | null {
  const raw = textField(data, [
    "billedAmount",
    "amount",
    "initialPrice",
    "recurringPrice",
    "refundAmount",
    "chargebackAmount",
  ]);
  if (!raw) return null;
  const normalized = raw.replace(",", ".");
  if (!/^\d+(\.\d{1,2})?$/.test(normalized)) return null;
  return Math.round(Number(normalized) * 100);
}

function currency(data: Record<string, unknown>): string | null {
  const raw = textField(data, [
    "billedCurrency",
    "currency",
    "currencyCode",
  ]);
  if (!raw) return null;
  if (/^\d{3}$/.test(raw)) return CURRENCY_BY_CODE[raw] ?? null;
  return /^[A-Za-z]{3}$/.test(raw) ? raw.toUpperCase() : null;
}

function isoDate(
  data: Record<string, unknown>,
  names: string[],
): string | null {
  const raw = textField(data, names);
  if (!raw) return null;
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
  if (request.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }
  if (Deno.env.get("CCBILL_ENABLED") !== "true") {
    return json({ error: "payment_not_enabled" }, 503);
  }

  const expectedSecret = Deno.env.get("CCBILL_WEBHOOK_SECRET") ?? "";
  const expectedAccount = Deno.env.get("CCBILL_ACCOUNT") ?? "";
  const expectedSubaccount = Deno.env.get("CCBILL_SUBACCOUNT") ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const secretKey = supabaseSecretKey();
  if (
    expectedSecret.length < 32 || !expectedAccount ||
    !expectedSubaccount || !supabaseUrl || !secretKey
  ) {
    return json({ error: "payment_not_configured" }, 503);
  }

  const url = new URL(request.url);
  const suppliedSecret =
    request.headers.get("x-domvibe-webhook-secret") ??
      url.searchParams.get("secret") ?? "";
  if (!constantTimeEqual(suppliedSecret, expectedSecret)) {
    return json({ error: "invalid_webhook_secret" }, 401);
  }

  const rawBody = await request.text();
  if (!rawBody || rawBody.length > 100_000) {
    return json({ error: "invalid_payload" }, 400);
  }

  let data: Record<string, unknown>;
  try {
    const contentType = request.headers.get("content-type") ?? "";
    if (contentType.includes("application/json")) {
      const parsed = JSON.parse(rawBody);
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
        throw new Error("not an object");
      }
      data = parsed as Record<string, unknown>;
    } else {
      data = Object.fromEntries(new URLSearchParams(rawBody).entries());
    }
  } catch {
    return json({ error: "invalid_payload" }, 400);
  }

  const eventType = textField(data, ["eventType", "event_type", "event"]);
  if (!eventType || !EVENT_TYPES.has(eventType)) {
    return json({ error: "unsupported_event" }, 400);
  }

  const account = textField(data, ["clientAccnum", "account", "clientAccount"]);
  const subaccount = textField(data, [
    "clientSubacc",
    "subaccount",
    "clientSubAccount",
  ]);
  if (account !== expectedAccount || subaccount !== expectedSubaccount) {
    return json({ error: "invalid_merchant_account" }, 401);
  }

  const subscriptionId = textField(data, [
    "subscriptionId",
    "subscription_id",
    "providerSubscriptionId",
  ]);
  const transactionId = textField(data, [
    "transactionId",
    "transaction_id",
    "providerTransactionId",
  ]);
  const checkoutSessionId = uuidOrNull(textField(data, [
    "domvibe_checkout_id",
    "domvibeCheckoutId",
    "checkoutSessionId",
    "checkout_session_id",
  ]));
  const eventAt = isoDate(data, [
    "timestamp",
    "eventDate",
    "event_at",
    "transactionDate",
    "date",
  ]);
  const payloadHash = await sha256Hex(rawBody);
  const eventKey = [
    eventType,
    transactionId ?? "no-transaction",
    subscriptionId ?? "no-subscription",
    eventAt ?? payloadHash,
  ].join(":");

  const response = await fetch(
    `${supabaseUrl}/rest/v1/rpc/apply_ccbill_webhook_event`,
    {
      method: "POST",
      headers: {
        apikey: secretKey,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        p_event_key: eventKey,
        p_event_type: eventType,
        p_payload_hash: payloadHash,
        p_event_at: eventAt,
        p_checkout_session_id: checkoutSessionId,
        p_provider_subscription_id: subscriptionId,
        p_provider_transaction_id: transactionId,
        p_amount_cents: amountCents(data),
        p_currency: currency(data),
        p_period_start: isoDate(data, [
          "periodStart",
          "currentPeriodStart",
          "startDate",
        ]),
        p_period_end: isoDate(data, [
          "periodEnd",
          "currentPeriodEnd",
          "nextRenewalDate",
          "renewalDate",
          "expirationDate",
          "expiryDate",
        ]),
      }),
    },
  );

  if (!response.ok) {
    // 500 demande à CCBill de réessayer; le détail interne n'est pas exposé.
    return json({ error: "webhook_processing_failed" }, 500);
  }

  const rows = await response.json();
  const result = Array.isArray(rows) ? rows[0] : rows;
  return json({
    status: result?.processing_status ?? "processed",
    subscription_status: result?.subscription_status ?? null,
    current_period_end: result?.current_period_end ?? null,
  });
});
