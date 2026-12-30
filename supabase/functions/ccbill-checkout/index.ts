// DomVibe — création d'une session de paiement CCBill FlexForms.
//
// DÉSACTIVÉ PAR DÉFAUT : tant que CCBILL_ENABLED n'est pas exactement
// "true" dans les secrets Supabase Edge Functions, cette fonction
// refuse toute demande. Aucun secret ne doit être placé dans ce fichier,
// dans GitHub, dans le navigateur ou dans le clavardage.
//
// Secrets serveur attendus seulement après approbation CCBill :
// CCBILL_ENABLED, CCBILL_ACCOUNT, CCBILL_SUBACCOUNT, CCBILL_FLEX_ID,
// CCBILL_SALT, CCBILL_CURRENCY_CODE (124 = CAD, à confirmer).

const ALLOWED_ORIGIN = "https://enviessecretes.app";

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

// MD5 requis par le formDigest CCBill Dynamic Pricing. Ce n'est pas
// utilisé pour protéger un mot de passe : CCBill impose ce format.
function md5(input: string): string {
  const rotateLeft = (value: number, bits: number) =>
    ((value << bits) | (value >>> (32 - bits))) >>> 0;
  const add = (...values: number[]) =>
    values.reduce((sum, value) => (sum + value) >>> 0, 0);
  const bytes = new TextEncoder().encode(input);
  const bitLengthLow = (bytes.length << 3) >>> 0;
  const bitLengthHigh = Math.floor(bytes.length / 0x20000000) >>> 0;
  const paddedLength = (((bytes.length + 9 + 63) >> 6) << 6);
  const padded = new Uint8Array(paddedLength);
  padded.set(bytes);
  padded[bytes.length] = 0x80;
  const view = new DataView(padded.buffer);
  view.setUint32(paddedLength - 8, bitLengthLow, true);
  view.setUint32(paddedLength - 4, bitLengthHigh, true);

  const shifts = [
    7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
    5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
    4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
    6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
  ];
  const constants = Array.from({ length: 64 }, (_, i) =>
    Math.floor(Math.abs(Math.sin(i + 1)) * 0x100000000) >>> 0
  );

  let a0 = 0x67452301;
  let b0 = 0xefcdab89;
  let c0 = 0x98badcfe;
  let d0 = 0x10325476;

  for (let offset = 0; offset < paddedLength; offset += 64) {
    const words = Array.from({ length: 16 }, (_, i) =>
      view.getUint32(offset + i * 4, true)
    );
    let a = a0;
    let b = b0;
    let c = c0;
    let d = d0;

    for (let i = 0; i < 64; i++) {
      let f: number;
      let g: number;
      if (i < 16) {
        f = ((b & c) | (~b & d)) >>> 0;
        g = i;
      } else if (i < 32) {
        f = ((d & b) | (~d & c)) >>> 0;
        g = (5 * i + 1) % 16;
      } else if (i < 48) {
        f = (b ^ c ^ d) >>> 0;
        g = (3 * i + 5) % 16;
      } else {
        f = (c ^ (b | ~d)) >>> 0;
        g = (7 * i) % 16;
      }
      const next = d;
      d = c;
      c = b;
      b = add(
        b,
        rotateLeft(
          add(a, f, constants[i], words[g]),
          shifts[i],
        ),
      );
      a = next;
    }

    a0 = add(a0, a);
    b0 = add(b0, b);
    c0 = add(c0, c);
    d0 = add(d0, d);
  }

  return [a0, b0, c0, d0]
    .map((value) => {
      const bytesOut = new Uint8Array(4);
      new DataView(bytesOut.buffer).setUint32(0, value, true);
      return [...bytesOut]
        .map((byte) => byte.toString(16).padStart(2, "0"))
        .join("");
    })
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
  if (Deno.env.get("CCBILL_ENABLED") !== "true") {
    return json({
      error: "payment_not_enabled",
      message: "Le paiement CCBill n’est pas encore activé.",
    }, 503);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const publishableKey = supabasePublishableKey();
  const secretKey = supabaseSecretKey();
  const account = Deno.env.get("CCBILL_ACCOUNT") ?? "";
  const subaccount = Deno.env.get("CCBILL_SUBACCOUNT") ?? "";
  const flexId = Deno.env.get("CCBILL_FLEX_ID") ?? "";
  const salt = Deno.env.get("CCBILL_SALT") ?? "";
  const currencyCode = Deno.env.get("CCBILL_CURRENCY_CODE") ?? "124";

  if (
    !supabaseUrl || !publishableKey || !secretKey ||
    !/^\d{6}$/.test(account) || !/^\d{4}$/.test(subaccount) ||
    !flexId || !salt || !/^\d{3}$/.test(currencyCode)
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
    `${supabaseUrl}/rest/v1/rpc/create_ccbill_checkout_session`,
    {
      method: "POST",
      headers: {
        apikey: secretKey,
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

  const price = (Number(session.price_cents) / 100).toFixed(2);
  const period = String(session.period_days);
  const numRebills = "99";
  const formDigest = md5(
    `${price}${period}${price}${period}${numRebills}${currencyCode}${salt}`,
  );

  const checkoutUrl = new URL(
    `https://api.ccbill.com/wap-frontflex/flexforms/${encodeURIComponent(flexId)}`,
  );
  checkoutUrl.searchParams.set("clientAccnum", account);
  checkoutUrl.searchParams.set("clientSubacc", subaccount);
  checkoutUrl.searchParams.set("initialPrice", price);
  checkoutUrl.searchParams.set("initialPeriod", period);
  checkoutUrl.searchParams.set("recurringPrice", price);
  checkoutUrl.searchParams.set("recurringPeriod", period);
  checkoutUrl.searchParams.set("numRebills", numRebills);
  checkoutUrl.searchParams.set("currencyCode", currencyCode);
  checkoutUrl.searchParams.set("formDigest", formDigest);
  // Identifiant opaque seulement : aucun courriel ni pseudo.
  // Confirmer avec CCBill que ce champ personnalisé revient au webhook.
  checkoutUrl.searchParams.set(
    "domvibe_checkout_id",
    String(session.checkout_session_id),
  );

  return json({
    checkout_url: checkoutUrl.toString(),
    expires_at: session.expires_at,
  });
});
