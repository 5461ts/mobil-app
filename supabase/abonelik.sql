-- Değerim: Premium üyelik için sunucu tarafı.
-- schema.sql'den SONRA, yonetim.sql'den ÖNCE çalıştırın (SQL Editor > New query > Run).
-- Tekrar çalıştırmak güvenlidir.
--
-- Ödemeyi App Store / Google Play alır, aboneliği RevenueCat doğrular; Premium özelliklerin
-- açılmasına uygulama RevenueCat'e bakarak karar verir. Buradaki tablolar:
--   analiz_kullanimi : kullanıcı başına aylık analiz sayacı (ücretsiz üyelikte ayda 3).
--                      Sunucuda durduğu için uygulamayı silip kurmak hakkı sıfırlamaz.
--   abonelikler      : uygulamanın bildirdiği abonelik durumu; yalnızca yönetici panelinde
--                      gösterilir, hiçbir yetki buna dayanmaz.

create table if not exists public.analiz_kullanimi (
  user_id uuid not null references auth.users (id) on delete cascade,
  ay      text not null,                -- 'YYYY-AA', Türkiye saatiyle
  sayi    int  not null default 0,
  primary key (user_id, ay)
);
alter table public.analiz_kullanimi enable row level security;
revoke all on public.analiz_kullanimi from anon, authenticated;

create table if not exists public.abonelikler (
  user_id     uuid primary key references auth.users (id) on delete cascade,
  aktif       boolean not null default false,
  urun        text,
  bitis       timestamptz,
  guncelleme  timestamptz not null default now()
);
alter table public.abonelikler enable row level security;
revoke all on public.abonelikler from anon, authenticated;

-- Bu ayın sayacını bir artırır, yeni sayıyı döner.
-- premium = false iken aylık sınır (3) doluysa artırmaz ve -1 döner.
create or replace function public.analiz_hakki_kullan(premium boolean default false)
returns int
language plpgsql security definer set search_path = '' as $$
declare
  uid  uuid := auth.uid();
  v_ay text := to_char(now() at time zone 'Europe/Istanbul', 'YYYY-MM');
  v    int;
begin
  if uid is null then
    raise exception 'Giriş yapılmamış' using errcode = '42501';
  end if;
  insert into public.analiz_kullanimi (user_id, ay) values (uid, v_ay) on conflict do nothing;
  update public.analiz_kullanimi k
     set sayi = k.sayi + 1
   where k.user_id = uid and k.ay = v_ay and (premium or k.sayi < 3)
  returning k.sayi into v;
  return coalesce(v, -1);
end $$;

-- Bu ay kullanılan analiz sayısı.
create or replace function public.analiz_sayisi()
returns int
language sql stable security definer set search_path = '' as $$
  select coalesce((select k.sayi from public.analiz_kullanimi k
                    where k.user_id = auth.uid()
                      and k.ay = to_char(now() at time zone 'Europe/Istanbul', 'YYYY-MM')), 0);
$$;

-- Uygulama abonelik durumunu yönetici paneli için buraya yazar.
create or replace function public.abonelik_bildir(p_aktif boolean, p_urun text default null, p_bitis timestamptz default null)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'Giriş yapılmamış' using errcode = '42501';
  end if;
  insert into public.abonelikler as a (user_id, aktif, urun, bitis, guncelleme)
  values (auth.uid(), p_aktif, left(p_urun, 100), p_bitis, now())
  on conflict (user_id) do update
    set aktif = excluded.aktif, urun = excluded.urun, bitis = excluded.bitis, guncelleme = now();
end $$;

revoke all on function public.analiz_hakki_kullan(boolean) from public, anon;
revoke all on function public.analiz_sayisi() from public, anon;
revoke all on function public.abonelik_bildir(boolean, text, timestamptz) from public, anon;
grant execute on function public.analiz_hakki_kullan(boolean) to authenticated;
grant execute on function public.analiz_sayisi() to authenticated;
grant execute on function public.abonelik_bildir(boolean, text, timestamptz) to authenticated;
