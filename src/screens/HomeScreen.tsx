import React, { useMemo } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { BarList } from '../components/charts';
import { Card, SectionTitle } from '../components/ui';
import { allDistricts, nationalAverage, PROVINCES } from '../data/locations';
import { PROPERTY_LABELS, PropertyType, ValuationResult } from '../engine/valuation';
import { sayi, tlKisa } from '../lib/format';
import { colors, typeColors } from '../theme';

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
  const risers = useMemo(
    () =>
      [...allDistricts()]
        .sort((a, b) => b.trend - a.trend)
        .slice(0, 5)
        .map((x) => ({ label: x.name, sub: x.il, value: x.trend })),
    [],
  );

  return (
    <ScrollView contentContainerStyle={styles.content}>
      <View style={styles.hero}>
        <Text style={styles.brand}>Değerim</Text>
        <Text style={styles.heroTitle}>Ev, arsa ve tarlanızın değerini saniyeler içinde öğrenin</Text>
        <Text style={styles.heroSub}>
          {PROVINCES.length} il, {allDistricts().length} ilçe için bölge fiyatları, trendler ve yatırım analizi.
        </Text>
      </View>

      <SectionTitle>Ne değerlemek istersiniz?</SectionTitle>
      <View style={styles.grid}>
        {(Object.keys(PROPERTY_LABELS) as PropertyType[]).map((t) => (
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
          <Avg label="Konut" value={nationalAverage('konut')} color={typeColors.daire} />
          <Avg label="Arsa" value={nationalAverage('arsa')} color={typeColors.arsa} />
          <Avg label="Tarla" value={nationalAverage('tarla')} color={typeColors.tarla} />
        </View>
        <Text style={styles.small}>₺/m² · Yıllık ortalama artış %{sayi(nationalAverage('trend'), 1)}</Text>
      </Card>

      <Card>
        <SectionTitle>En çok değer kazanan ilçeler</SectionTitle>
        <BarList data={risers} format={(n) => `%${n}`} color={colors.success} />
      </Card>

      <Card>
        <SectionTitle>Bölge raporları</SectionTitle>
        <View style={styles.provinceWrap}>
          {PROVINCES.map((p) => (
            <Pressable key={p.name} onPress={() => onOpenRegion(p.name)} style={styles.provinceChip}>
              <Text style={styles.provinceText}>{p.name}</Text>
            </Pressable>
          ))}
        </View>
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
