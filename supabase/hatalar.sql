-- Değerim — uygulama hata (çökme) kayıtları
-- yonetim.sql'den SONRA çalıştırın: SQL Editor → New query → bu dosyanın tamamı → Run.
-- Birden fazla kez çalıştırmak güvenlidir.
--
-- Uygulama beklenmeyen bir hata olduğunda buraya ANONİM bir kayıt yazar (flutter_app/lib/services/hata_kaydi.dart):
-- hata mesajı, teknik iz (stack trace), platform ve uygulama sürümü. Kullanıcı kimliği, e-posta veya rapor içeriği
-- yazılmaz. Kayıtları yalnızca yönetici panelindeki "Uygulama hataları" bölümü okur; 90 günden eskiler silinir.

create table if not exists public.hata_kayitlari (
  id       bigint generated always as identity primary key,
  zaman    timestamptz not null default now(),
  kaynak   text not null default 'flutter' check (char_length(kaynak) <= 20),
  platform text check (char_length(platform) <= 20),
  surum    text check (char_length(surum) <= 30),
  mesaj    text not null check (char_length(mesaj) <= 1000),
  yigin    text check (char_length(yigin) <= 8000)
);

create index if not exists hata_kayitlari_zaman on public.hata_kayitlari (zaman desc);

-- Herkes yalnızca EKLEYEBİLİR (okuyamaz, değiştiremez, silemez).
alter table public.hata_kayitlari enable row level security;
revoke all on public.hata_kayitlari from anon, authenticated;
grant insert (kaynak, platform, surum, mesaj, yigin) on public.hata_kayitlari to anon, authenticated;

drop policy if exists "hata ekle" on public.hata_kayitlari;
create policy "hata ekle" on public.hata_kayitlari
  for insert to anon, authenticated
  with check (true);

-- Yönetici paneli: son hatalar, aynı mesajlar gruplanmış. Her çağrıda 90 günden eski kayıtlar silinir.
drop function if exists public.yonetim_hatalar();
create function public.yonetim_hatalar()
returns table (
  mesaj     text,
  adet      bigint,
  ilk       timestamptz,
  son       timestamptz,
  platform  text,
  surum     text,
  yigin     text
)
language plpgsql volatile security definer set search_path = '' as $$
#variable_conflict use_column
begin
  if not public.yonetici_mi() then
    raise exception 'Bu işlem için yönetici yetkisi gerekir' using errcode = '42501';
  end if;
  delete from public.hata_kayitlari where zaman < now() - interval '90 days';
  return query
    select h.mesaj,
           count(*)                                         as adet,
           min(h.zaman)                                     as ilk,
           max(h.zaman)                                     as son,
           string_agg(distinct h.platform, ', ')            as platform,
           max(h.surum)                                     as surum,
           (array_agg(h.yigin order by h.zaman desc))[1]    as yigin
      from public.hata_kayitlari h
     group by h.mesaj
     order by max(h.zaman) desc
     limit 100;
end $$;

revoke all on function public.yonetim_hatalar() from public, anon;
grant execute on function public.yonetim_hatalar() to authenticated;
