-- Değerim — yönetici paneli (https://5461ts.github.io/mobil-app/yonetim/)
-- schema.sql ve abonelik.sql'den SONRA çalıştırın: SQL Editor → New query → bu dosyanın tamamı → Run.
-- Birden fazla kez çalıştırmak güvenlidir.
--
-- Güvenlik: panel sayfası yalnızca publishable anahtarı kullanır. Kullanıcı listesine erişim,
-- aşağıdaki fonksiyonların içinde "giriş yapan kişi yoneticiler tablosunda mı?" denetimiyle korunur.
-- Yönetici eklemek (hesap önce uygulamadan açılmış olmalı):
--   insert into public.yoneticiler (user_id)
--   select id from auth.users where email = 'sizin@adresiniz.com'
--   on conflict do nothing;

create table if not exists public.yoneticiler (
  user_id uuid        primary key references auth.users (id) on delete cascade,
  eklenme timestamptz not null default now()
);

-- Tabloya doğrudan kimse erişemez (politika yok); yalnızca aşağıdaki fonksiyonlar okur.
alter table public.yoneticiler enable row level security;
revoke all on public.yoneticiler from anon, authenticated;

create or replace function public.yonetici_mi() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.yoneticiler y where y.user_id = auth.uid());
$$;

-- Tüm üyeler: profil bilgileri (user_metadata), kayıt/doğrulama/son giriş tarihleri, rapor sayısı.
-- Sütunlar değiştiğinde eski tanım silinir (dönüş tipi "create or replace" ile değişmez).
drop function if exists public.yonetim_kullanicilar();
create function public.yonetim_kullanicilar()
returns table (
  id           uuid,
  eposta       text,
  ad_soyad     text,
  telefon      text,
  tur          text,
  il           text,
  kayit        timestamptz,
  dogrulandi   timestamptz,
  son_giris    timestamptz,
  rapor_sayisi bigint,
  son_rapor    timestamptz,
  yonetici     boolean,
  bu_ay_analiz int,
  premium      boolean,
  premium_urun text,
  premium_bitis timestamptz
)
language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin
  if not public.yonetici_mi() then
    raise exception 'Bu işlem için yönetici yetkisi gerekir' using errcode = '42501';
  end if;
  return query
    select u.id,
           u.email::text,
           u.raw_user_meta_data ->> 'ad_soyad',
           u.raw_user_meta_data ->> 'telefon',
           u.raw_user_meta_data ->> 'tur',
           u.raw_user_meta_data ->> 'il',
           u.created_at,
           u.email_confirmed_at,
           u.last_sign_in_at,
           (select count(*) from public.raporlar r where r.user_id = u.id),
           (select max(r.olusturma) from public.raporlar r where r.user_id = u.id),
           exists (select 1 from public.yoneticiler y where y.user_id = u.id),
           coalesce((select k.sayi from public.analiz_kullanimi k
                      where k.user_id = u.id
                        and k.ay = to_char(now() at time zone 'Europe/Istanbul', 'YYYY-MM')), 0),
           coalesce(a.aktif and (a.bitis is null or a.bitis > now()), false),
           a.urun,
           a.bitis
    from auth.users u
    left join public.abonelikler a on a.user_id = u.id
    where u.deleted_at is null
    order by u.created_at desc;
end $$;

-- Raporlar (son 1000): bir kullanıcınınki ya da hepsi. Rapor içeriğinin tamamı değil, özet sütunlar.
create or replace function public.yonetim_raporlar(kullanici uuid default null)
returns table (
  id        text,
  user_id   uuid,
  tip       text,
  il        text,
  ilce      text,
  deger     numeric,
  olusturma timestamptz
)
language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin
  if not public.yonetici_mi() then
    raise exception 'Bu işlem için yönetici yetkisi gerekir' using errcode = '42501';
  end if;
  return query
    select r.id, r.user_id, r.tip, r.il, r.ilce, r.deger, r.olusturma
    from public.raporlar r
    where kullanici is null or r.user_id = kullanici
    order by r.olusturma desc
    limit 1000;
end $$;

-- Davetli yönetici: e-postası bu tabloya yazılan hesap, e-postasını doğruladığı anda yönetici olur.
--   insert into public.yonetici_davetleri (eposta) values ('sizin@adresiniz.com') on conflict do nothing;
create table if not exists public.yonetici_davetleri (
  eposta  text        primary key,
  eklenme timestamptz not null default now()
);
alter table public.yonetici_davetleri enable row level security;
revoke all on public.yonetici_davetleri from anon, authenticated;

create or replace function public.yonetici_davetini_uygula() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.email_confirmed_at is not null
     and exists (select 1 from public.yonetici_davetleri d where lower(d.eposta) = lower(new.email)) then
    insert into public.yoneticiler (user_id) values (new.id) on conflict do nothing;
  end if;
  return new;
end $$;
revoke all on function public.yonetici_davetini_uygula() from public, anon, authenticated;

drop trigger if exists yonetici_daveti on auth.users;
create trigger yonetici_daveti after insert or update of email_confirmed_at on auth.users
  for each row execute function public.yonetici_davetini_uygula();

revoke all on function public.yonetici_mi() from public, anon;
revoke all on function public.yonetim_kullanicilar() from public, anon;
revoke all on function public.yonetim_raporlar(uuid) from public, anon;
grant execute on function public.yonetici_mi() to authenticated;
grant execute on function public.yonetim_kullanicilar() to authenticated;
grant execute on function public.yonetim_raporlar(uuid) to authenticated;
