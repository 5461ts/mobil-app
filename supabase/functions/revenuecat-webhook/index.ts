// RevenueCat → Supabase: abonelik durumunu sunucu tarafında doğrulanmış olarak kaydeder.
//
// RevenueCat, abonelik başladığında, yenilendiğinde, iptal edildiğinde ya da süresi dolduğunda bu adrese
// POST atar. İşlev durumu public.abonelik_dogrulanan tablosuna yazar; analiz_hakki_kullan() Premium kararını
// bu tablodan verir (supabase/abonelik-dogrulama.sql).
//
// Kurulum (yayin/ABONELIK-KURULUMU.md, 5. adım):
//   1. Supabase → Edge Functions → Secrets: REVENUECAT_WEBHOOK_SECRET = uzun rastgele bir metin.
//   2. RevenueCat → Integrations → Webhooks: URL = https://<proje>.supabase.co/functions/v1/revenuecat-webhook,
//      Authorization header = aynı metin.
// Gizli değer tanımlı değilse işlev her isteği reddeder.

import { createClient } from "jsr:@supabase/supabase-js@2";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Süresi dolan / iade edilen abonelik pasif olur; diğer olaylarda bitiş tarihine bakılır.
const PASIF_OLAYLAR = new Set(["EXPIRATION"]);

function esit(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let fark = 0;
  for (let i = 0; i < a.length; i++) fark |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return fark === 0;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Yalnızca POST", { status: 405 });

  const gizli = Deno.env.get("REVENUECAT_WEBHOOK_SECRET") ?? "";
  if (!gizli) return new Response("Webhook gizli değeri tanımlı değil", { status: 503 });
  const gelen = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  if (!esit(gelen, gizli)) return new Response("Yetkisiz", { status: 401 });

  let govde: { event?: Record<string, unknown> };
  try {
    govde = await req.json();
  } catch {
    return new Response("Geçersiz JSON", { status: 400 });
  }
  const olay = govde.event ?? {};
  const tur = String(olay.type ?? "");
  if (tur === "TEST") return new Response("ok");

  // Uygulama RevenueCat'e Supabase kullanıcı kimliğiyle giriş yapar (lib/services/abonelik.dart).
  const adaylar = [olay.app_user_id, olay.original_app_user_id, ...((olay.aliases as unknown[]) ?? [])]
    .map((x) => String(x ?? ""));
  const userId = adaylar.find((x) => UUID.test(x));
  if (!userId) return new Response("Kullanıcı kimliği yok, atlandı");

  const yetkiler = (olay.entitlement_ids as string[] | null) ?? [];
  if (yetkiler.length > 0 && !yetkiler.includes("premium")) return new Response("premium dışı, atlandı");

  const bitisMs = typeof olay.expiration_at_ms === "number" ? olay.expiration_at_ms : null;
  const bitis = bitisMs ? new Date(bitisMs) : null;
  const aktif = !PASIF_OLAYLAR.has(tur) && (bitis === null || bitis.getTime() > Date.now());

  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { error } = await supabase.from("abonelik_dogrulanan").upsert({
    user_id: userId,
    aktif,
    urun: olay.product_id ? String(olay.product_id).slice(0, 100) : null,
    bitis: bitis?.toISOString() ?? null,
    son_olay: tur.slice(0, 40),
    guncelleme: new Date().toISOString(),
  });
  if (error) {
    // Kullanıcı silinmişse (yabancı anahtar hatası) RevenueCat'in tekrar denemesine gerek yok.
    if (error.code === "23503") return new Response("Kullanıcı yok, atlandı");
    console.error(error);
    return new Response("Kayıt hatası", { status: 500 });
  }
  return new Response("ok");
});
