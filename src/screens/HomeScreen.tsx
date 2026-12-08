import React, { useMemo } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { BarList } from '../components/charts';
import { Card, SectionTitle, SelectField } from '../components/ui';
import { AKTIF_TIPLER, KONUT_AKTIF } from '../config';
import { allDistricts, dataSourceSummary, getProvinces, nationalAverage, provinceAverage } from '../data/locations';
import { PROPERTY_LABELS, PropertyType, ValuationResult } from '../engine/valuation';
import { sayi, tlKisa } from '../lib/format';
import { colors, typeColors } from '../theme';

const POPULER_ILLER = ['İstanbul', 'Ankara', 'İzmir', 'Antalya', 'Bursa', 'Muğla', 'Kocaeli', 'Mersin', 'Adana', 'Konya', 'Gaziantep', 'Kayseri'];

const ICONS: Record<PropertyType, string> = { daire: '🏢', mustakil: '🏡', arsa: '📐', tarla: '🌾' };
const DESC: Record<PropertyType, string> = {
  daire: 'Apartman dairesi',
  mustakil: 'Bahçeli ev, villa',
  arsa: 'İmarlı / imarsız',
  tarla: 'Tarım arazisi',
};

export default function HomeScreen({
  onStart,
  onOpenRegion,
  recent,
  onOpenResult,
}: {
  onStart: (t: PropertyType) => void;
  onOpenRegion: (il: string) => void;
  recent: ValuationResult[];
  onOpenResult: (r: ValuationResult) => void;
}) {
  // KFE bölge bazlı olduğundan il ortalaması üzerinden sıralanır
  const risers = useMemo(
    () =>
      getProvinces()
        .map((p) => ({ label: p.name, value: provinceAverage(p, 'trend'), sub: `${p.districts.length} ilçe` }))
        .sort((a, b) => b.value - a.value)
        .slice(0, 5),
    [],
  );

  return (
    <ScrollView contentContainerStyle={styles.content}>
      <View style={styles.hero}>
        <Text style={styles.brand}>Değerim</Text>
        <Text style={styles.heroTitle}>{KONUT_AKTIF ? 'Ev, arsa' : 'Arsa'} ve tarlanızın değerini saniyeler içinde öğrenin</Text>
        <Text style={styles.heroSub}>
          {getProvinces().length} il, {allDistricts().length} ilçe için bölge fiyatları, trendler ve yatırım analizi.
        </Text>
      </View>

      <SectionTitle>Ne değerlemek istersiniz?</SectionTitle>
      <View style={styles.grid}>
        {AKTIF_TIPLER.map((t) => (
          <Pressable
            key={t}
            onPress={() => onStart(t)}
            style={({ pressed }) => [styles.tile, { borderTopColor: typeColors[t] }, pressed && { opacity: 0.8 }]}
          >
            <Text style={styles.tileIcon}>{ICONS[t]}</Text>
            <Text style={styles.tileTitle}>{PROPERTY_LABELS[t]}</Text>
            <Text style={styles.tileDesc}>{DESC[t]}</Text>
          </Pressable>
        ))}
      </View>

      <Card>
        <SectionTitle>Türkiye ortalamaları</SectionTitle>
        <View style={styles.avgRow}>
          {KONUT_AKTIF ? <Avg label="Konut" value={nationalAverage('konut')} color={typeColors.daire} /> : null}
          <Avg label="Arsa" value={nationalAverage('arsa')} color={typeColors.arsa} />
          <Avg label="Tarla" value={nationalAverage('tarla')} color={typeColors.tarla} />
        </View>
        <Text style={styles.small}>₺/m² · Yıllık ortalama artış %{sayi(nationalAverage('trend'), 1)}</Text>
      </Card>

      <DataSourceCard />

      <Card>
        <SectionTitle>En çok değer kazanan iller</SectionTitle>
        <BarList data={risers} format={(n) => `%${sayi(n, 1)}`} color={colors.success} />
      </Card>

      <Card>
        <SectionTitle>Bölge raporları</SectionTitle>
        <View style={styles.provinceWrap}>
          {POPULER_ILLER.filter((il) => getProvinces().some((p) => p.name === il)).map((il) => (
            <Pressable key={il} onPress={() => onOpenRegion(il)} style={styles.provinceChip}>
              <Text style={styles.provinceText}>{il}</Text>
            </Pressable>
          ))}
        </View>
        <View style={{ height: 12 }} />
        <SelectField
          label={`Tüm iller (${getProvinces().length})`}
          value={undefined}
          options={getProvinces().map((p) => p.name)}
          onChange={onOpenRegion}
          placeholder="İl arayın ve seçin"
        />
      </Card>

      {recent.length ? (
        <Card>
          <SectionTitle>Son analizler</SectionTitle>
          {recent.slice(0, 3).map((r) => (
            <Pressable key={r.id} onPress={() => onOpenResult(r)} style={styles.recent}>
              <View style={{ flex: 1 }}>
                <Text style={styles.recentTitle}>
                  {PROPERTY_LABELS[r.input.type]} · {r.input.ilce}, {r.input.il}
                </Text>
                <Text style={styles.small}>{sayi(r.input.alan)} m²</Text>
              </View>
              <Text style={styles.recentValue}>{tlKisa(r.deger)}</Text>
            </Pressable>
          ))}
        </Card>
      ) : null}
    </ScrollView>
  );
}

function DataSourceCard() {
  const src = dataSourceSummary();
  return (
    <Card>
      <SectionTitle>Veri kaynakları</SectionTitle>
      <View style={styles.srcRow}>
        <View style={[styles.srcDot, { backgroundColor: src.kfe ? colors.success : colors.accent }]} />
        <Text style={styles.srcText}>{src.kfe ?? 'TCMB Konut Fiyat Endeksi henüz yüklenmedi (trendler tahmini)'}</Text>
      </View>
      <View style={styles.srcRow}>
        <View style={[styles.srcDot, { backgroundColor: src.fiyat.startsWith('Örnek') ? colors.accent : colors.success }]} />
        <Text style={styles.srcText}>m² fiyatları: {src.fiyat}</Text>
      </View>
      <Text style={styles.small}>Veri güncelleme tarihi: {src.tarih}</Text>
    </Card>
  );
}

function Avg({ label, value, color }: { label: string; value: number; color: string }) {
  return (
    <View style={[styles.avg, { borderLeftColor: color }]}>
      <Text style={styles.small}>{label}</Text>
      <Text style={styles.avgValue}>{sayi(value)}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  content: { padding: 16, paddingBottom: 40 },
  hero: { backgroundColor: colors.primary, borderRadius: 20, padding: 20, marginBottom: 20 },
  brand: { color: '#C9F2E6', fontWeight: '800', fontSize: 14, letterSpacing: 1, textTransform: 'uppercase' },
  heroTitle: { color: '#fff', fontSize: 24, fontWeight: '800', marginTop: 8, lineHeight: 30 },
  heroSub: { color: '#DDF5EE', fontSize: 14, marginTop: 8 },
  grid: { flexDirection: 'row', flexWrap: 'wrap', gap: 12, marginBottom: 16 },
  tile: {
    width: '47.5%',
    flexGrow: 1,
    backgroundColor: colors.card,
    borderRadius: 16,
    padding: 16,
    borderTopWidth: 4,
    shadowColor: '#0F172A',
    shadowOpacity: 0.06,
    shadowRadius: 10,
    shadowOffset: { width: 0, height: 3 },
    elevation: 2,
  },
  tileIcon: { fontSize: 28 },
  tileTitle: { fontSize: 16, fontWeight: '700', color: colors.text, marginTop: 8 },
  tileDesc: { fontSize: 12, color: colors.muted, marginTop: 2 },
  srcRow: { flexDirection: 'row', alignItems: 'center', marginBottom: 6 },
  srcDot: { width: 10, height: 10, borderRadius: 5, marginRight: 8 },
  srcText: { fontSize: 13, color: colors.text, flex: 1 },
  avgRow: { flexDirection: 'row', gap: 10 },
  avg: { flex: 1, borderLeftWidth: 4, paddingLeft: 10, paddingVertical: 4 },
  avgValue: { fontSize: 18, fontWeight: '800', color: colors.text },
  small: { fontSize: 12, color: colors.muted, marginTop: 4 },
  provinceWrap: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  provinceChip: { backgroundColor: colors.primarySoft, paddingHorizontal: 12, paddingVertical: 8, borderRadius: 99 },
  provinceText: { color: colors.primaryDark, fontWeight: '600' },
  recent: {
    flexDirection: 'row',
    alignItems: 'center',
    paddingVertical: 10,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: colors.border,
  },
  recentTitle: { fontSize: 14, fontWeight: '600', color: colors.text },
  recentValue: { fontSize: 15, fontWeight: '800', color: colors.primary },
});
