import React, { useMemo, useState } from 'react';
import { KeyboardAvoidingView, Linking, Platform, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { Button, Card, Chips, Label, NumberField, SelectField, TextField, ToggleRow } from '../components/ui';
import { getProvinces } from '../data/locations';
import { PROPERTY_LABELS, PropertyType, valuate, ValuationInput, ValuationResult } from '../engine/valuation';
import { donum } from '../lib/format';
import { colors, typeColors } from '../theme';

const TYPES: PropertyType[] = ['daire', 'mustakil', 'arsa', 'tarla'];

/** TKGM'nin resmi Parsel Sorgu uygulaması (açık bir API'si yok; kullanıcı sorgulayıp sonucu girer) */
export const PARSEL_SORGU_URL = 'https://parselsorgu.tkgm.gov.tr/';

const PARSEL_IPUCU: Record<PropertyType, string> = {
  daire: 'Binanın bulunduğu ada/parsel. Daire alanı olarak tapudaki brüt m²’yi girin.',
  mustakil: 'Parsel Sorgu’daki yüzölçümünü aşağıdaki “Bahçe / arsa payı” alanına yazın.',
  arsa: 'Parsel Sorgu’daki yüzölçümünü ve niteliği kontrol edip aşağıya yazın.',
  tarla: 'Parsel Sorgu’daki yüzölçümünü (m²) ve niteliği kontrol edip aşağıya yazın.',
};

function defaults(type: PropertyType, prev?: Partial<ValuationInput>): ValuationInput {
  // Tip değişse de konum ve tapu bilgisi (aynı taşınmaz) korunur
  const base = { il: prev?.il ?? '', ilce: prev?.ilce ?? '', mahalle: prev?.mahalle, ada: prev?.ada, parsel: prev?.parsel };
  switch (type) {
    case 'daire':
      return { ...base, type, alan: 110, odaSayisi: '3+1', binaYasi: 8, kat: 'ara', isitma: 'kombi', asansor: true, otopark: false, siteIcinde: false, havuz: false, manzara: 'yok' };
    case 'mustakil':
      return { ...base, type, alan: 180, odaSayisi: '4+1', binaYasi: 10, isitma: 'kombi', bahceAlani: 300, otopark: true, havuz: false, manzara: 'yok' };
    case 'arsa':
      return { ...base, type, alan: 500, imar: 'konut', emsal: 1.5, yolCephesi: true, altyapi: true, egim: 'duz', koseParsel: false, hisseli: false };
    case 'tarla':
      return { ...base, type, alan: 10000, araziTipi: 'kuru', suKaynagi: 'yok', toprak: 'orta', merkezeUzaklik: 20, yolCephesi: true, elektrik: false, egim: 'duz', hisseli: false };
  }
}

export default function ValuationScreen({
  initialType,
  onResult,
}: {
  initialType: PropertyType;
  onResult: (r: ValuationResult) => void;
}) {
  const [form, setForm] = useState<ValuationInput>(() => defaults(initialType));
  const set = <K extends keyof ValuationInput>(k: K, v: ValuationInput[K]) => setForm((f) => ({ ...f, [k]: v }));

  const province = useMemo(() => getProvinces().find((p) => p.name === form.il), [form.il]);
  const isKonut = form.type === 'daire' || form.type === 'mustakil';
  const canSubmit = !!form.il && !!form.ilce && !!form.alan && form.alan > 0;

  return (
    <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
        <Text style={styles.h1}>Değer Analizi</Text>
        <Text style={styles.lead}>Gayrimenkulün bilgilerini girin, bölge verisiyle tahmini piyasa değerini hesaplayalım.</Text>

        <Card>
          <Label>Gayrimenkul tipi</Label>
          <View style={styles.typeRow}>
            {TYPES.map((t) => {
              const active = form.type === t;
              return (
                <Text
                  key={t}
                  onPress={() => setForm((f) => defaults(t, f))}
                  style={[
                    styles.typeBtn,
                    active && { backgroundColor: typeColors[t], color: '#fff', borderColor: typeColors[t] },
                  ]}
                >
                  {PROPERTY_LABELS[t]}
                </Text>
              );
            })}
          </View>

          <Label>İl</Label>
          <SelectField
            label="İl seçin"
            value={form.il}
            options={getProvinces().map((p) => p.name)}
            onChange={(v) => setForm((f) => ({ ...f, il: v, ilce: '' }))}
            placeholder="İl seçin"
          />
          <Label>İlçe</Label>
          <SelectField
            label="İlçe seçin"
            value={form.ilce}
            options={province?.districts.map((x) => x.name) ?? []}
            onChange={(v) => set('ilce', v)}
            placeholder={form.il ? 'İlçe seçin' : 'Önce il seçin'}
            disabled={!form.il}
          />
          <Label>Mahalle (isteğe bağlı)</Label>
          <TextField value={form.mahalle} onChange={(v) => set('mahalle', v)} placeholder="Örn. Cumhuriyet Mah." />

          <View style={styles.row2}>
            <View style={{ flex: 1 }}>
              <Label>Ada</Label>
              <TextField value={form.ada} onChange={(v) => set('ada', v)} placeholder="Örn. 123" />
            </View>
            <View style={{ flex: 1 }}>
              <Label>Parsel</Label>
              <TextField value={form.parsel} onChange={(v) => set('parsel', v)} placeholder="Örn. 45" />
            </View>
          </View>
          <Pressable
            accessibilityRole="link"
            onPress={() => Linking.openURL(PARSEL_SORGU_URL).catch(() => {})}
            style={({ pressed }) => [styles.parselBtn, pressed && { opacity: 0.7 }]}
          >
            <Text style={styles.parselBtnText}>🔎 TKGM Parsel Sorgu’da bak</Text>
          </Pressable>
          <Text style={styles.parselHint}>{PARSEL_IPUCU[form.type]}</Text>

          <Label>
            {isKonut ? 'Brüt alan' : 'Yüzölçümü'}
            {form.type === 'tarla' && form.alan ? `  (${donum(form.alan)} dönüm)` : ''}
          </Label>
          <NumberField key={form.type} value={form.alan} onChange={(n) => set('alan', n ?? 0)} suffix="m²" />
          {isKonut ? (
            <>
              <Label>Net alan (isteğe bağlı)</Label>
              <NumberField key={`net-${form.type}`} value={form.netAlan} onChange={(n) => set('netAlan', n)} suffix="m²" placeholder="Örn. 95" />
            </>
          ) : null}
        </Card>

        {isKonut ? (
          <Card>
            <Text style={styles.cardTitle}>Yapı özellikleri</Text>
            <Label>Oda sayısı</Label>
            <Chips
              options={['1+0', '1+1', '2+1', '3+1', '4+1', '5+1', '6+'].map((x) => ({ value: x, label: x }))}
              value={form.odaSayisi}
              onChange={(v) => set('odaSayisi', v)}
            />
            <Label>Banyo sayısı</Label>
            <Chips
              options={[1, 2, 3, 4].map((n) => ({ value: String(n), label: n === 4 ? '4+' : String(n) }))}
              value={String(Math.min(4, form.banyoSayisi ?? 1))}
              onChange={(v) => set('banyoSayisi', Number(v))}
            />
            <Label>Bina yaşı</Label>
            <NumberField key={`yas-${form.type}`} value={form.binaYasi} onChange={(n) => set('binaYasi', n)} suffix="yıl" />
            {form.type === 'daire' ? (
              <>
                <Label>Bulunduğu kat</Label>
                <Chips
                  options={[
                    { value: 'bodrum', label: 'Bodrum' },
                    { value: 'zemin', label: 'Zemin/Bahçe' },
                    { value: 'ara', label: 'Ara kat' },
                    { value: 'enUst', label: 'En üst' },
                    { value: 'dubleks', label: 'Dubleks' },
                  ]}
                  value={form.kat}
                  onChange={(v) => set('kat', v)}
                />
                <Label>Binanın kat sayısı (isteğe bağlı)</Label>
                <NumberField key="katSayisi" value={form.binaKatSayisi} onChange={(n) => set('binaKatSayisi', n == null ? undefined : Math.round(n))} placeholder="Örn. 6" />
              </>
            ) : (
              <>
                <Label>Bahçe / arsa payı</Label>
                <NumberField key="bahce" value={form.bahceAlani} onChange={(n) => set('bahceAlani', n)} suffix="m²" />
              </>
            )}
            <Label>Isıtma</Label>
            <Chips
              options={[
                { value: 'kombi', label: 'Kombi' },
                { value: 'merkezi', label: 'Merkezi' },
                { value: 'yerden', label: 'Yerden' },
                { value: 'klima', label: 'Klima' },
                { value: 'soba', label: 'Soba' },
              ]}
              value={form.isitma}
              onChange={(v) => set('isitma', v)}
            />
            <Label>Cephe</Label>
            <Chips
              options={[
                { value: 'belirsiz', label: 'Bilmiyorum' },
                { value: 'guney', label: 'Güney' },
                { value: 'dogu', label: 'Doğu' },
                { value: 'bati', label: 'Batı' },
                { value: 'kuzey', label: 'Kuzey' },
              ]}
              value={form.cephe ?? 'belirsiz'}
              onChange={(v) => set('cephe', v)}
            />
            <Label>Manzara</Label>
            <Chips
              options={[
                { value: 'yok', label: 'Yok' },
                { value: 'sehir', label: 'Şehir' },
                { value: 'doga', label: 'Doğa' },
                { value: 'deniz', label: 'Deniz' },
              ]}
              value={form.manzara}
              onChange={(v) => set('manzara', v)}
            />
            <View style={{ marginTop: 12 }}>
              {form.type === 'daire' ? (
                <>
                  <ToggleRow label="Site içinde" value={form.siteIcinde} onChange={(v) => set('siteIcinde', v)} />
                  <ToggleRow label="Asansör" value={form.asansor} onChange={(v) => set('asansor', v)} />
                </>
              ) : null}
              <ToggleRow label="Otopark / garaj" value={form.otopark} onChange={(v) => set('otopark', v)} />
              <ToggleRow label="Havuz" value={form.havuz} onChange={(v) => set('havuz', v)} />
            </View>
            <Label>Tapu durumu</Label>
            {form.type === 'daire' ? (
              <Chips
                options={[
                  { value: 'katMulkiyeti', label: 'Kat mülkiyeti' },
                  { value: 'katIrtifaki', label: 'Kat irtifakı' },
                  { value: 'hisseli', label: 'Hisseli' },
                  { value: 'kooperatif', label: 'Kooperatif' },
                ]}
                value={form.tapuDurumu ?? 'katMulkiyeti'}
                onChange={(v) => set('tapuDurumu', v)}
              />
            ) : (
              <ToggleRow label="Hisseli tapu" value={form.hisseli} onChange={(v) => set('hisseli', v)} />
            )}
            <Label>Kullanım durumu</Label>
            <Chips
              options={[
                { value: 'bos', label: 'Boş' },
                { value: 'mulkSahibi', label: 'Mülk sahibi oturuyor' },
                { value: 'kiracili', label: 'Kiracılı' },
              ]}
              value={form.kullanim ?? 'bos'}
              onChange={(v) => set('kullanim', v)}
            />
          </Card>
        ) : null}

        {form.type === 'arsa' ? (
          <Card>
            <Text style={styles.cardTitle}>İmar ve parsel</Text>
            <Label>İmar durumu</Label>
            <Chips
              options={[
                { value: 'konut', label: 'Konut' },
                { value: 'ticari', label: 'Ticari' },
                { value: 'konutTicari', label: 'Konut + Ticari' },
                { value: 'turizm', label: 'Turizm' },
                { value: 'sanayi', label: 'Sanayi' },
                { value: 'imarsiz', label: 'İmarsız' },
              ]}
              value={form.imar}
              onChange={(v) => set('imar', v)}
            />
            {form.imar !== 'imarsiz' ? (
              <>
                <Label>Emsal (KAKS)</Label>
                <NumberField key="emsal" value={form.emsal} onChange={(n) => set('emsal', n)} placeholder="Örn. 1.50" />
              </>
            ) : null}
            <Label>Eğim</Label>
            <Chips
              options={[
                { value: 'duz', label: 'Düz' },
                { value: 'hafif', label: 'Hafif eğimli' },
                { value: 'dik', label: 'Dik' },
              ]}
              value={form.egim}
              onChange={(v) => set('egim', v)}
            />
            <View style={{ marginTop: 12 }}>
              <ToggleRow label="Yola cephesi var" value={form.yolCephesi} onChange={(v) => set('yolCephesi', v)} />
              <ToggleRow label="Köşe parsel" value={form.koseParsel} onChange={(v) => set('koseParsel', v)} />
              <ToggleRow label="Altyapı (su, elektrik, kanalizasyon)" value={form.altyapi} onChange={(v) => set('altyapi', v)} />
              <ToggleRow label="Hisseli tapu" value={form.hisseli} onChange={(v) => set('hisseli', v)} />
            </View>
          </Card>
        ) : null}

        {form.type === 'tarla' ? (
          <Card>
            <Text style={styles.cardTitle}>Arazi özellikleri</Text>
            <Label>Arazi niteliği</Label>
            <Chips
              options={[
                { value: 'kuru', label: 'Kuru tarla' },
                { value: 'sulu', label: 'Sulu tarla' },
                { value: 'bahce', label: 'Bağ / bahçe' },
                { value: 'zeytinlik', label: 'Zeytinlik' },
                { value: 'cayir', label: 'Çayır' },
              ]}
              value={form.araziTipi}
              onChange={(v) => set('araziTipi', v)}
            />
            <Label>Ürün / kullanım durumu</Label>
            <Chips
              options={[
                { value: 'bos', label: 'Boş' },
                { value: 'ekili', label: 'Ekili (yıllık ürün)' },
                { value: 'dikili', label: 'Dikili (ağaçlı)' },
              ]}
              value={form.urunDurumu ?? 'bos'}
              onChange={(v) => set('urunDurumu', v)}
            />
            <Label>Su kaynağı</Label>
            <Chips
              options={[
                { value: 'yok', label: 'Yok' },
                { value: 'kanal', label: 'Sulama kanalı' },
                { value: 'kuyu', label: 'Ruhsatlı kuyu' },
              ]}
              value={form.suKaynagi}
              onChange={(v) => set('suKaynagi', v)}
            />
            <Label>Toprak kalitesi</Label>
            <Chips
              options={[
                { value: 'iyi', label: 'İyi' },
                { value: 'orta', label: 'Orta' },
                { value: 'zayif', label: 'Zayıf' },
              ]}
              value={form.toprak}
              onChange={(v) => set('toprak', v)}
            />
            <Label>Eğim</Label>
            <Chips
              options={[
                { value: 'duz', label: 'Düz' },
                { value: 'hafif', label: 'Hafif eğimli' },
                { value: 'dik', label: 'Dik' },
              ]}
              value={form.egim}
              onChange={(v) => set('egim', v)}
            />
            <Label>İlçe merkezine uzaklık</Label>
            <NumberField key="km" value={form.merkezeUzaklik} onChange={(n) => set('merkezeUzaklik', n)} suffix="km" />
            <View style={{ marginTop: 12 }}>
              <ToggleRow label="Yola cephesi var" value={form.yolCephesi} onChange={(v) => set('yolCephesi', v)} />
              <ToggleRow label="Elektrik mevcut" value={form.elektrik} onChange={(v) => set('elektrik', v)} />
              <ToggleRow label="Hisseli tapu" value={form.hisseli} onChange={(v) => set('hisseli', v)} />
            </View>
          </Card>
        ) : null}

        <Button
          title={canSubmit ? 'Değeri Hesapla' : 'İl, ilçe ve alan girin'}
          disabled={!canSubmit}
          onPress={() => {
            const r = valuate(form);
            if (r) onResult(r);
          }}
        />
        <Text style={styles.note}>
          Sonuçlar bölgesel örnek veriye dayalı tahmindir; resmi ekspertiz (SPK lisanslı değerleme) yerine geçmez.
        </Text>
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

const styles = StyleSheet.create({
  parselBtn: {
    marginTop: 10,
    paddingVertical: 10,
    borderRadius: 12,
    borderWidth: 1,
    borderColor: colors.primary,
    alignItems: 'center',
  },
  parselBtnText: { color: colors.primary, fontWeight: '700', fontSize: 14 },
  parselHint: { fontSize: 12, color: colors.muted, marginTop: 6 },
  content: { padding: 16, paddingBottom: 40 },
  h1: { fontSize: 26, fontWeight: '800', color: colors.text },
  lead: { fontSize: 14, color: colors.muted, marginTop: 4, marginBottom: 16 },
  cardTitle: { fontSize: 16, fontWeight: '700', color: colors.text },
  typeRow: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  typeBtn: {
    paddingHorizontal: 14,
    paddingVertical: 10,
    borderRadius: 12,
    borderWidth: 1,
    borderColor: colors.border,
    backgroundColor: '#F8FAFC',
    color: colors.text,
    fontWeight: '600',
    overflow: 'hidden',
  },
  row2: { flexDirection: 'row', gap: 12 },
  note: { fontSize: 12, color: colors.muted, textAlign: 'center', marginTop: 12 },
});
