-- Değerim: sunucu tarafında doğrulanan Premium durumu.
-- abonelik.sql'den SONRA çalıştırın. Tekrar çalıştırmak güvenlidir.
--
-- Sorun: analiz_hakki_kullan() "Premium mı?" bilgisini uygulamadan alıyordu; uygulamayı kurcalayan biri
-- ayda 3 analiz sınırını aşabilirdi.
-- Çözüm: RevenueCat, abonelik her değiştiğinde supabase/functions/revenuecat-webhook işlevini çağırır;
-- işlev durumu bu tabloya yazar. Tabloya yalnızca o işlev (service_role) yazabilir, uygulama yazamaz.
--
-- Geçiş: Webhook henüz kurulmadıysa (tablo boşsa) eski davranış sürer, uygulamanın bildirdiği bilgi kullanılır.
-- RevenueCat'ten ilk kayıt geldiği andan itibaren yalnızca bu tablodaki doğrulanmış durum geçerlidir.

create table if not exists public.abonelik_dogrulanan (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  aktif      boolean not null default false,
  urun       text,
  bitis      timestamptz,
  son_olay   text,
  guncelleme timestamptz not null default now()
);
alter table public.abonelik_dogrulanan enable row level security;
revoke all on public.abonelik_dogrulanan from anon, authenticated;

create or replace function public.analiz_hakki_kullan(premium boolean default false)
returns int
language plpgsql security definer set search_path = '' as $$
declare
  uid  uuid := auth.uid();
  v_ay text := to_char(now() at time zone 'Europe/Istanbul', 'YYYY-MM');
  v_premium boolean;
  v    int;
begin
  if uid is null then
    raise exception 'Giriş yapılmamış' using errcode = '42501';
  end if;
  if exists (select 1 from public.abonelik_dogrulanan) then
    -- Webhook kurulu: yalnızca RevenueCat'in doğruladığı durum geçerli.
    select coalesce(bool_or(d.aktif and (d.bitis is null or d.bitis > now())), false)
      into v_premium
      from public.abonelik_dogrulanan d
     where d.user_id = uid;
  else
    -- Webhook henüz kurulmadı: geçiş dönemi, uygulamanın bildirdiği bilgi.
    v_premium := coalesce(premium, false);
  end if;
  insert into public.analiz_kullanimi (user_id, ay) values (uid, v_ay) on conflict do nothing;
  update public.analiz_kullanimi k
     set sayi = k.sayi + 1
   where k.user_id = uid and k.ay = v_ay and (v_premium or k.sayi < 3)
  returning k.sayi into v;
  return coalesce(v, -1);
end $$;

revoke all on function public.analiz_hakki_kullan(boolean) from public, anon;
grant execute on function public.analiz_hakki_kullan(boolean) to authenticated;
