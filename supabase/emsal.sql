-- Değerim: kullanıcıların bildirdiği gerçek satış / ilan fiyatları (emsal).
-- schema.sql ve yonetim.sql'den SONRA çalıştırın. Tekrar çalıştırmak güvenlidir.
--
-- Akış: uygulamada "Gerçek satış bildir" → emsal_bildir() → durum 'beklemede'
--       yönetici panelinde Onayla/Reddet → yonetim_emsal_karar()
--       "Piyasa verisini güncelle" iş akışı onayli_emsaller()'i okur ve ilçe fiyatlarına katar.
-- onayli_emsaller() herkese açıktır ama kişisel bilgi döndürmez (kim bildirdiği yoktur).

create table if not exists public.emsal_bildirimleri (
  id           bigint generated always as identity primary key,
  user_id      uuid references auth.users (id) on delete set null,
  il           text    not null,
  ilce         text    not null,
  mahalle      text,
  tip          text    not null check (tip in ('arsa', 'tarla')),
  tur          text    not null check (tur in ('satis', 'ilan')),
  alan_m2      numeric not null check (alan_m2 > 0),
  fiyat_tl     numeric not null check (fiyat_tl > 0),
  tarih        text    not null check (tarih ~ '^\d{4}-(0[1-9]|1[0-2])$'),
  aciklama     text,
  durum        text    not null default 'beklemede' check (durum in ('beklemede', 'onaylandi', 'reddedildi')),
  olusturma    timestamptz not null default now(),
  karar_tarihi timestamptz
);
create index if not exists emsal_bildirimleri_durum on public.emsal_bildirimleri (durum, olusturma desc);
create index if not exists emsal_bildirimleri_kullanici on public.emsal_bildirimleri (user_id, olusturma desc);
alter table public.emsal_bildirimleri enable row level security;
revoke all on public.emsal_bildirimleri from anon, authenticated;

-- Uygulamadan bildirim. Hata mesajları Türkçedir ve kullanıcıya gösterilir.
create or replace function public.emsal_bildir(
  p_il text, p_ilce text, p_mahalle text, p_tip text, p_tur text,
  p_alan numeric, p_fiyat numeric, p_tarih text, p_aciklama text default null)
returns bigint
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  bu_ay text := to_char(now() at time zone 'Europe/Istanbul', 'YYYY-MM');
  m2 numeric;
  yeni bigint;
begin
  if uid is null then
    raise exception 'Giriş yapılmamış' using errcode = '42501';
  end if;
  if (select count(*) from public.emsal_bildirimleri e
       where e.user_id = uid and e.olusturma > now() - interval '1 day') >= 10 then
    raise exception 'Bugün için bildirim sınırına ulaştınız. Yarın tekrar deneyin.' using errcode = 'P0001';
  end if;
  if coalesce(trim(p_il), '') = '' or coalesce(trim(p_ilce), '') = '' then
    raise exception 'İl ve ilçe gerekli.' using errcode = 'P0001';
  end if;
  if p_alan is null or p_alan <= 0 or p_alan > 10000000 then
    raise exception 'Alanı metrekare olarak girin.' using errcode = 'P0001';
  end if;
  if p_fiyat is null or p_fiyat <= 0 then
    raise exception 'Fiyatı TL olarak girin.' using errcode = 'P0001';
  end if;
  m2 := p_fiyat / p_alan;
  if m2 < 1 or m2 > 1000000 then
    raise exception 'Fiyat ile alan uyumsuz görünüyor (m² fiyatı %). Rakamları kontrol edin.', round(m2) using errcode = 'P0001';
  end if;
  if p_tarih is null or p_tarih !~ '^\d{4}-(0[1-9]|1[0-2])$' or p_tarih > bu_ay
     or p_tarih < to_char((now() at time zone 'Europe/Istanbul') - interval '36 months', 'YYYY-MM') then
    raise exception 'Tarih son 3 yıl içinde bir ay olmalı.' using errcode = 'P0001';
  end if;
  insert into public.emsal_bildirimleri (user_id, il, ilce, mahalle, tip, tur, alan_m2, fiyat_tl, tarih, aciklama)
  values (uid, left(trim(p_il), 60), left(trim(p_ilce), 60), nullif(left(trim(coalesce(p_mahalle, '')), 80), ''),
          p_tip, p_tur, p_alan, p_fiyat, p_tarih, nullif(left(trim(coalesce(p_aciklama, '')), 300), ''))
  returning id into yeni;
  return yeni;
end $$;

-- Kullanıcının kendi bildirimleri ve durumları.
create or replace function public.emsal_bildirimlerim()
returns table (id bigint, il text, ilce text, tip text, tur text, alan_m2 numeric, fiyat_tl numeric,
               tarih text, durum text, olusturma timestamptz)
language sql stable security definer set search_path = '' as $$
  select e.id, e.il, e.ilce, e.tip, e.tur, e.alan_m2, e.fiyat_tl, e.tarih, e.durum, e.olusturma
  from public.emsal_bildirimleri e
  where e.user_id = auth.uid()
  order by e.olusturma desc
  limit 100;
$$;

-- Onaylı kayıtlar (piyasa verisi iş akışı okur). Kişisel bilgi içermez.
create or replace function public.onayli_emsaller()
returns table (il text, ilce text, mahalle text, tip text, alan_m2 numeric, fiyat_tl numeric, tur text, tarih text)
language sql stable security definer set search_path = '' as $$
  select e.il, e.ilce, e.mahalle, e.tip, e.alan_m2, e.fiyat_tl, e.tur, e.tarih
  from public.emsal_bildirimleri e
  where e.durum = 'onaylandi'
  order by e.id;
$$;

-- Yönetici: bildirimleri listele.
create or replace function public.yonetim_emsaller(p_durum text default 'beklemede')
returns table (id bigint, eposta text, il text, ilce text, mahalle text, tip text, tur text, alan_m2 numeric,
               fiyat_tl numeric, tarih text, aciklama text, durum text, olusturma timestamptz, karar_tarihi timestamptz)
language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin
  if not public.yonetici_mi() then
    raise exception 'Bu işlem için yönetici yetkisi gerekir' using errcode = '42501';
  end if;
  return query
    select e.id, u.email::text, e.il, e.ilce, e.mahalle, e.tip, e.tur, e.alan_m2, e.fiyat_tl, e.tarih,
           e.aciklama, e.durum, e.olusturma, e.karar_tarihi
    from public.emsal_bildirimleri e
    left join auth.users u on u.id = e.user_id
    where p_durum is null or e.durum = p_durum
    order by e.olusturma desc
    limit 1000;
end $$;

-- Yönetici: onayla / reddet / beklemeye al.
create or replace function public.yonetim_emsal_karar(p_id bigint, p_durum text)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.yonetici_mi() then
    raise exception 'Bu işlem için yönetici yetkisi gerekir' using errcode = '42501';
  end if;
  if p_durum not in ('beklemede', 'onaylandi', 'reddedildi') then
    raise exception 'Geçersiz durum' using errcode = 'P0001';
  end if;
  update public.emsal_bildirimleri
     set durum = p_durum, karar_tarihi = case when p_durum = 'beklemede' then null else now() end
   where id = p_id;
end $$;

revoke all on function public.emsal_bildir(text, text, text, text, text, numeric, numeric, text, text) from public, anon;
revoke all on function public.emsal_bildirimlerim() from public, anon;
revoke all on function public.onayli_emsaller() from public;
revoke all on function public.yonetim_emsaller(text) from public, anon;
revoke all on function public.yonetim_emsal_karar(bigint, text) from public, anon;
grant execute on function public.emsal_bildir(text, text, text, text, text, numeric, numeric, text, text) to authenticated;
grant execute on function public.emsal_bildirimlerim() to authenticated;
grant execute on function public.onayli_emsaller() to anon, authenticated;
grant execute on function public.yonetim_emsaller(text) to authenticated;
grant execute on function public.yonetim_emsal_karar(bigint, text) to authenticated;
