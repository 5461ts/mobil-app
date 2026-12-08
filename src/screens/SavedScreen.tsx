import React from 'react';
import { FlatList, Pressable, StyleSheet, Text, View } from 'react-native';
import { Button } from '../components/ui';
import { PROPERTY_LABELS, ValuationResult } from '../engine/valuation';
import { sayi, tarih, tlKisa } from '../lib/format';
import { colors, typeColors } from '../theme';

export default function SavedScreen({
  items,
  onOpen,
  onNew,
}: {
  items: ValuationResult[];
  onOpen: (r: ValuationResult) => void;
  onNew: () => void;
}) {
  const toplam = items.reduce((s, r) => s + r.deger, 0);
  return (
    <FlatList
      data={items}
      keyExtractor={(r) => r.id}
      contentContainerStyle={styles.content}
      ListHeaderComponent={
        <View>
          <Text style={styles.h1}>Portföyüm</Text>
          <Text style={styles.lead}>
            {items.length ? `${items.length} kayıtlı analiz · toplam ${tlKisa(toplam)}` : 'Kaydettiğiniz analizler burada listelenir.'}
          </Text>
        </View>
      }
      ListEmptyComponent={
        <View style={styles.empty}>
          <Text style={{ fontSize: 40 }}>📁</Text>
          <Text style={styles.emptyText}>Henüz kayıtlı analiz yok.</Text>
          <Button title="İlk analizini yap" onPress={onNew} style={{ marginTop: 12, alignSelf: 'stretch' }} />
        </View>
      }
      renderItem={({ item: r }) => (
        <Pressable onPress={() => onOpen(r)} style={({ pressed }) => [styles.item, pressed && { opacity: 0.85 }]}>
          <View style={[styles.stripe, { backgroundColor: typeColors[r.input.type] }]} />
          <View style={{ flex: 1 }}>
            <Text style={styles.title}>
              {PROPERTY_LABELS[r.input.type]} · {r.input.ilce}, {r.input.il}
            </Text>
            <Text style={styles.sub}>
              {sayi(r.input.alan)} m² · {sayi(r.birimFiyat)} ₺/m² · {tarih(r.createdAt)}
            </Text>
          </View>
          <Text style={styles.value}>{tlKisa(r.deger)}</Text>
        </Pressable>
      )}
    />
  );
}

const styles = StyleSheet.create({
  content: { padding: 16, paddingBottom: 40 },
  h1: { fontSize: 26, fontWeight: '800', color: colors.text },
  lead: { fontSize: 14, color: colors.muted, marginTop: 4, marginBottom: 16 },
  empty: { alignItems: 'center', padding: 24, backgroundColor: colors.card, borderRadius: 18 },
  emptyText: { fontSize: 15, color: colors.muted, marginTop: 8 },
  item: {
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: colors.card,
    borderRadius: 14,
    padding: 14,
    marginBottom: 10,
    gap: 12,
  },
  stripe: { width: 6, alignSelf: 'stretch', borderRadius: 3 },
  title: { fontSize: 15, fontWeight: '700', color: colors.text },
  sub: { fontSize: 12, color: colors.muted, marginTop: 3 },
  value: { fontSize: 15, fontWeight: '800', color: colors.primary },
});
