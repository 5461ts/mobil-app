-- Değerim — Supabase veritabanı şeması
-- Supabase panelinde: SQL Editor → New query → bu dosyanın tamamını yapıştırın → Run.
-- Birden fazla kez çalıştırmak güvenlidir.

-- Kullanıcıların kaydettiği analiz raporları.
-- Rapor uygulamadaki JSON biçimiyle `veri` sütununda saklanır; diğer sütunlar listeleme/raporlama içindir.
create table if not exists public.raporlar (
  user_id    uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  id         text        not null,              -- uygulamanın verdiği rapor kimliği
  veri       jsonb       not null,
  tip        text        generated always as (veri -> 'input' ->> 'type') stored,
  il         text        generated always as (veri -> 'input' ->> 'il') stored,
  ilce       text        generated always as (veri -> 'input' ->> 'ilce') stored,
  deger      numeric     generated always as ((veri ->> 'deger')::numeric) stored,
  olusturma  timestamptz not null default now(),
  guncelleme timestamptz not null default now(),
  primary key (user_id, id),
  constraint rapor_boyutu check (pg_column_size(veri) < 64000)
);

create index if not exists raporlar_kullanici_tarih on public.raporlar (user_id, olusturma desc);

-- Satır düzeyi güvenlik: herkes yalnızca kendi raporlarını görür ve değiştirir.
alter table public.raporlar enable row level security;

drop policy if exists "kendi raporlarini okur" on public.raporlar;
drop policy if exists "kendi raporunu ekler" on public.raporlar;
drop policy if exists "kendi raporunu gunceller" on public.raporlar;
drop policy if exists "kendi raporunu siler" on public.raporlar;

create policy "kendi raporlarini okur" on public.raporlar
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "kendi raporunu ekler" on public.raporlar
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "kendi raporunu gunceller" on public.raporlar
  for update to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "kendi raporunu siler" on public.raporlar
  for delete to authenticated using ((select auth.uid()) = user_id);

revoke all on public.raporlar from anon;
grant select, insert, update, delete on public.raporlar to authenticated;

create or replace function public.raporlar_guncelleme() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.guncelleme := now();
  return new;
end $$;

drop trigger if exists raporlar_guncelleme on public.raporlar;
create trigger raporlar_guncelleme before update on public.raporlar
  for each row execute function public.raporlar_guncelleme();

-- Hesap silme (App Store ve KVKK gereği uygulama içinden yapılabilmeli).
-- Yalnızca giriş yapmış kullanıcının KENDİ hesabını siler; raporları "on delete cascade" ile gider.
create or replace function public.hesabimi_sil() returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Giriş yapılmamış';
  end if;
  delete from auth.users where id = uid;
end $$;

revoke all on function public.hesabimi_sil() from public, anon;
grant execute on function public.hesabimi_sil() to authenticated;
