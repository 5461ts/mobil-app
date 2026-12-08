import React from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { colors } from '../theme';

/** Dikey sütun grafiği. `highlightFrom` indeksinden sonraki sütunlar tahmin (kesikli) olarak çizilir. */
export function ColumnChart({
  data,
  format,
  height = 150,
  highlightFrom,
  color = colors.primary,
}: {
  data: { label: string; value: number }[];
  format: (n: number) => string;
  height?: number;
  highlightFrom?: number;
  color?: string;
}) {
  const max = Math.max(...data.map((d) => d.value), 1);
  return (
    <View>
      <View style={[styles.columns, { height }]}>
        {data.map((d, i) => {
          const h = Math.max(4, (d.value / max) * (height - 22));
          const forecast = highlightFrom != null && i >= highlightFrom;
          return (
            <View key={d.label + i} style={styles.colWrap}>
              <Text style={styles.colValue} numberOfLines={1}>
                {format(d.value)}
              </Text>
              <View
                style={[
                  styles.col,
                  { height: h, backgroundColor: forecast ? 'transparent' : color },
                  forecast && { borderWidth: 1.5, borderStyle: 'dashed', borderColor: color },
                ]}
              />
            </View>
          );
        })}
      </View>
      <View style={styles.labels}>
        {data.map((d, i) => (
          <Text key={d.label + i} style={styles.colLabel}>
            {d.label}
          </Text>
        ))}
      </View>
    </View>
  );
}

/** Yatay çubuk listesi (karşılaştırma). */
export function BarList({
  data,
  format,
  highlight,
  color = colors.primary,
}: {
  data: { label: string; value: number; sub?: string }[];
  format: (n: number) => string;
  highlight?: string;
  color?: string;
}) {
  const max = Math.max(...data.map((d) => d.value), 1);
  return (
    <View style={{ gap: 10 }}>
      {data.map((d) => {
        const active = d.label === highlight;
        return (
          <View key={d.label}>
            <View style={styles.barHead}>
              <Text style={[styles.barLabel, active && { color: colors.primary, fontWeight: '800' }]}>
                {d.label}
                {d.sub ? <Text style={styles.barSub}>  {d.sub}</Text> : null}
              </Text>
              <Text style={styles.barValue}>{format(d.value)}</Text>
            </View>
            <View style={styles.track}>
              <View
                style={[
                  styles.fill,
                  { width: `${(d.value / max) * 100}%`, backgroundColor: active ? colors.accent : color },
                ]}
              />
            </View>
          </View>
        );
      })}
    </View>
  );
}

/** Yarım daire yerine sade, yatay skor göstergesi. */
export function ScoreMeter({ value, label }: { value: number; label: string }) {
  const c = value >= 70 ? colors.success : value >= 45 ? colors.accent : colors.danger;
  const text = value >= 70 ? 'Güçlü' : value >= 45 ? 'Orta' : 'Zayıf';
  return (
    <View>
      <View style={styles.barHead}>
        <Text style={styles.barLabel}>{label}</Text>
        <Text style={[styles.score, { color: c }]}>
          {value}
          <Text style={styles.barSub}> / 100 · {text}</Text>
        </Text>
      </View>
      <View style={[styles.track, { height: 12 }]}>
        <View style={[styles.fill, { width: `${value}%`, backgroundColor: c }]} />
      </View>
    </View>
  );
}

/** Değer aralığı göstergesi: alt sınır — tahmin — üst sınır, bölge ortalamasıyla. */
export function RangeBar({ low, mid, high, avg, format }: {
  low: number;
  mid: number;
  high: number;
  avg: number;
  format: (n: number) => string;
}) {
  const min = Math.min(low, avg) * 0.92;
  const max = Math.max(high, avg) * 1.08;
  const pos = (v: number) => `${((v - min) / (max - min)) * 100}%` as const;
  return (
    <View style={{ marginTop: 8 }}>
      <View style={styles.rangeTrack}>
        <View style={[styles.rangeFill, { left: pos(low), width: `${((high - low) / (max - min)) * 100}%` }]} />
        <View style={[styles.rangeMid, { left: pos(mid) }]} />
        <View style={[styles.rangeRef, { left: pos(avg) }]} />
      </View>
      <View style={styles.rangeLegend}>
        <Text style={styles.barSub}>Alt: {format(low)}</Text>
        <Text style={styles.barSub}>Üst: {format(high)}</Text>
      </View>
      <View style={styles.legendRow}>
        <View style={[styles.dot, { backgroundColor: colors.navy }]} />
        <Text style={styles.barSub}>Tahmin</Text>
        <View style={[styles.dot, { backgroundColor: colors.accent, marginLeft: 12 }]} />
        <Text style={styles.barSub}>Bölge ortalaması (aynı alan)</Text>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  columns: { flexDirection: 'row', alignItems: 'flex-end', gap: 6 },
  colWrap: { flex: 1, alignItems: 'center', justifyContent: 'flex-end' },
  col: { width: '78%', borderTopLeftRadius: 6, borderTopRightRadius: 6 },
  colValue: { fontSize: 9, color: colors.muted, marginBottom: 4 },
  labels: { flexDirection: 'row', gap: 6, marginTop: 6 },
  colLabel: { flex: 1, textAlign: 'center', fontSize: 11, color: colors.muted },
  barHead: { flexDirection: 'row', justifyContent: 'space-between', marginBottom: 4 },
  barLabel: { fontSize: 14, color: colors.text, flexShrink: 1 },
  barSub: { fontSize: 12, color: colors.muted, fontWeight: '400' },
  barValue: { fontSize: 13, color: colors.text, fontWeight: '700' },
  track: { height: 8, backgroundColor: '#EEF2F6', borderRadius: 99, overflow: 'hidden' },
  fill: { height: '100%', borderRadius: 99 },
  score: { fontSize: 16, fontWeight: '800' },
  rangeTrack: { height: 14, backgroundColor: '#EEF2F6', borderRadius: 99, justifyContent: 'center' },
  rangeFill: { position: 'absolute', height: 14, backgroundColor: colors.primarySoft, borderRadius: 99, borderWidth: 1, borderColor: colors.primary },
  rangeMid: { position: 'absolute', width: 4, height: 22, marginLeft: -2, backgroundColor: colors.navy, borderRadius: 2 },
  rangeRef: { position: 'absolute', width: 4, height: 22, marginLeft: -2, backgroundColor: colors.accent, borderRadius: 2 },
  rangeLegend: { flexDirection: 'row', justifyContent: 'space-between', marginTop: 6 },
  legendRow: { flexDirection: 'row', alignItems: 'center', marginTop: 6 },
  dot: { width: 8, height: 8, borderRadius: 4, marginRight: 4 },
});
