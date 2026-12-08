import React from 'react';
import { ScrollView, Share, StyleSheet, Text, View } from 'react-native';
import { ColumnChart, RangeBar, ScoreMeter } from '../components/charts';
import { Button, Card, SectionTitle, Stat } from '../components/ui';
import { PROPERTY_LABELS, ValuationResult } from '../engine/valuation';
import { donum, sayi, tarih, tl, tlKisa, yuzde } from '../lib/format';
import { colors, typeColors } from '../theme';

export default function ResultScreen({
  result,
  saved,
  onSave,
  onDelete,
  onNew,
}: {
  result: ValuationResult;
  saved: boolean;
  onSave: () => void;
  onDelete: () => void;
  onNew: () => void;
}) {
  const r = result;
  const i = r.input;
  const isKonut = i.type === 'daire' || i.type === 'mustakil';
  const fark = r.birimFiyat / r.bolgeBirimFiyat;
  const avgTotal = r.bolgeBirimFiyat * i.alan;
  const konum = [i.mahalle, i.ilce, i.il].filter(Boolean).join(', ');

  const share = () => {
    const lines = [
      `${PROPERTY_LABELS[i.type]} değer analizi — ${konum}`,
      `Alan: ${sayi(i.alan)} m²${i.type === 'tarla' ? ` (${donum(i.alan)} dönüm)` : ''}`,
      `Tahmini değer: ${tl(r.deger)}`,
      `Aralık: ${tl(r.altSinir)} – ${tl(r.ustSinir)}`,
      `Birim fiyat: ${tl(r.birimFiyat)}/m²`,
      `Güven: %${r.guven}`,
    ];
    Share.share({ message: lines.join('\n') }).catch(() => {});
  };

  return (
    <ScrollView contentContainerStyle={styles.content}>
      <View style={[styles.hero, { backgroundColor: colors.navy }]}>
        <View style={styles.heroTop}>
          <Text style={[styles.badge, { backgroundColor: typeColors[i.type] }]}>{PROPERTY_LABELS[i.type]}</Text>
          <Text style={styles.heroDate}>{tarih(r.createdAt)}</Text>
        </View>
        <Text style={styles.heroLoc}>{konum}</Text>
        {i.ada && i.parsel ? <Text style={styles.heroSub}>Ada {i.ada} / Parsel {i.parsel}</Text> : null}
        <Text style={styles.heroLabel}>Tahmini piyasa değeri</Text>
        <Text style={styles.heroValue} adjustsFontSizeToFit numberOfLines={1}>
          {tl(r.deger)}
        </Text>
        <Text style={styles.heroRange}>
          {tlKisa(r.altSinir)} – {tlKisa(r.ustSinir)}  ·  Güven %{r.guven}
        </Text>
      </View>

      <Card>
        <View style={styles.stats}>
          <Stat label="Birim fiyat" value={`${sayi(r.birimFiyat)} ₺/m²`} sub={`Bölge: ${sayi(r.bolgeBirimFiyat)} ₺/m²`} />
          <Stat
            label="Bölgeye göre"
            value={yuzde(fark)}
            sub={fark >= 1 ? 'ortalamanın üstünde' : 'ortalamanın altında'}
            tone={fark >= 1 ? 'up' : 'down'}
          />
        </View>
        <View style={[styles.stats, { marginTop: 10 }]}>
          <Stat label="Alan" value={`${sayi(i.alan)} m²`} sub={i.type === 'tarla' ? `${donum(i.alan)} dönüm` : undefined} />
          <Stat
            label="Yıllık bölge artışı"
            value={`%${sayi(r.district.trend, 1)}`}
            sub={r.district.trendKaynagi === 'kfe' ? 'TCMB KFE, 12 ay' : 'son 12 ay (tahmini)'}
            tone="up"
          />
        </View>
        <RangeBar low={r.altSinir} mid={r.deger} high={r.ustSinir} avg={avgTotal} format={tlKisa} />
      </Card>

      {isKonut && r.aylikKira && r.amortisman ? (
        <Card>
          <SectionTitle>Kira ve amortisman</SectionTitle>
          <View style={styles.stats}>
            <Stat label="Tahmini aylık kira" value={tl(r.aylikKira)} />
            <Stat label="Amortisman" value={`${sayi(r.amortisman, 1)} yıl`} sub={`Brüt getiri %${sayi(r.district.kiraGetirisi, 1)}`} />
          </View>
        </Card>
      ) : null}

      <Card>
        <SectionTitle>Değeri etkileyen faktörler</SectionTitle>
        {r.factors
          .filter((f) => Math.abs(f.multiplier - 1) > 0.004)
          .map((f) => {
            const up = f.multiplier >= 1;
            return (
              <View key={f.label} style={styles.factor}>
                <Text style={styles.factorLabel}>{f.label}</Text>
                <Text
                  style={[
                    styles.factorVal,
                    { color: up ? colors.success : colors.danger, backgroundColor: up ? colors.successSoft : colors.dangerSoft },
                  ]}
                >
                  {yuzde(f.multiplier)}
                </Text>
              </View>
            );
          })}
        {i.type === 'mustakil' && i.bahceAlani ? (
          <Text style={styles.small}>Değere ayrıca {sayi(i.bahceAlani)} m² bahçe / arsa payı eklendi.</Text>
        ) : null}
      </Card>

      <Card>
        <SectionTitle>Birim fiyat geçmişi ve tahmin</SectionTitle>
        <ColumnChart
          data={[
            ...r.gecmis.map((g) => ({ label: `'${String(g.yil).slice(2)}`, value: g.deger })),
            ...r.projeksiyon.map((p) => ({ label: `'${String(p.yil).slice(2)}`, value: r.birimFiyat * (p.deger / r.deger) })),
          ]}
          format={(n) => (n >= 1000 ? `${Math.round(n / 1000)}B` : String(Math.round(n)))}
          highlightFrom={r.gecmis.length}
          color={typeColors[i.type]}
        />
        <Text style={styles.small}>
          {r.gecmisKaynagi === 'kfe'
            ? `Geçmiş yıllar TCMB Konut Fiyat Endeksi (${r.district.bolge}) ile hesaplandı. `
            : 'Geçmiş yıllar bölge trendinden türetilmiş tahmindir. '}
          Kesikli sütunlar senaryo tahminidir (₺/m²).
        </Text>
        <View style={[styles.stats, { marginTop: 12 }]}>
          {r.projeksiyon.map((p) => (
            <Stat compact key={p.yil} label={`${p.yil}`} value={tlKisa(p.deger)} />
          ))}
        </View>
      </Card>

      <Card>
        <SectionTitle>Yatırım değerlendirmesi</SectionTitle>
        <ScoreMeter value={r.yatirimSkoru} label="Yatırım skoru" />
        <Text style={[styles.small, { marginTop: 10 }]}>
          Skor; bölgenin son 12 aylık fiyat artışı, {isKonut ? 'kira getirisi' : 'arazi likiditesi'} ve tahmini değerin bölge
          ortalamasına göre konumuyla hesaplanır.
        </Text>
      </Card>

      <View style={{ gap: 10 }}>
        {!saved ? <Button title="Analizi Kaydet" onPress={onSave} /> : <Button title="Kayıttan Sil" variant="danger" onPress={onDelete} />}
        <Button title="Paylaş" variant="outline" onPress={share} />
        <Button title="Yeni Analiz" variant="outline" onPress={onNew} />
      </View>
      <Text style={styles.disclaimer}>
        Fiyat kaynağı: {r.district.kaynak && r.district.kaynak !== 'ornek-tahmin' ? r.district.kaynak : 'örnek tahmini veri'}
        {r.district.veriTarihi ? ` (${r.district.veriTarihi})` : ''}.{' '}
        Bu rapor bilgilendirme amaçlıdır. Kesin değer için yerinde inceleme yapan lisanslı bir değerleme uzmanına başvurun.
      </Text>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  content: { padding: 16, paddingBottom: 40 },
  hero: { borderRadius: 20, padding: 20, marginBottom: 12 },
  heroTop: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' },
  badge: { color: '#fff', fontWeight: '700', fontSize: 12, paddingHorizontal: 10, paddingVertical: 4, borderRadius: 99, overflow: 'hidden' },
  heroDate: { color: '#9FB3C8', fontSize: 12 },
  heroLoc: { color: '#fff', fontSize: 17, fontWeight: '700', marginTop: 12 },
  heroSub: { color: '#9FB3C8', fontSize: 13, marginTop: 2 },
  heroLabel: { color: '#9FB3C8', fontSize: 13, marginTop: 16 },
  heroValue: { color: '#fff', fontSize: 34, fontWeight: '800', marginTop: 2 },
  heroRange: { color: '#C9F2E6', fontSize: 14, marginTop: 4 },
  stats: { flexDirection: 'row', gap: 10 },
  factor: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingVertical: 9,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: colors.border,
  },
  factorLabel: { fontSize: 14, color: colors.text, flex: 1, paddingRight: 8 },
  factorVal: { fontSize: 13, fontWeight: '700', paddingHorizontal: 8, paddingVertical: 3, borderRadius: 8, overflow: 'hidden' },
  small: { fontSize: 12, color: colors.muted, marginTop: 8 },
  disclaimer: { fontSize: 12, color: colors.muted, textAlign: 'center', marginTop: 16 },
});
