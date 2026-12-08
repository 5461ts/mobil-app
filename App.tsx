import { StatusBar } from 'expo-status-bar';
import React, { useCallback, useEffect, useState } from 'react';
import { BackHandler, Pressable, StyleSheet, Text, View } from 'react-native';
import { SafeAreaProvider, useSafeAreaInsets } from 'react-native-safe-area-context';
import { AKTIF_TIPLER } from './src/config';
import { subscribeMarket } from './src/data/locations';
import { PropertyType, ValuationResult } from './src/engine/valuation';
import { refreshMarketData } from './src/lib/remoteData';
import { loadSaved, persistSaved } from './src/lib/storage';
import HomeScreen from './src/screens/HomeScreen';
import RegionScreen from './src/screens/RegionScreen';
import ResultScreen from './src/screens/ResultScreen';
import SavedScreen from './src/screens/SavedScreen';
import ValuationScreen from './src/screens/ValuationScreen';
import { colors } from './src/theme';

type Tab = 'home' | 'valuation' | 'region' | 'saved';

const TABS: { key: Tab; label: string; icon: string }[] = [
  { key: 'home', label: 'Ana Sayfa', icon: '⌂' },
  { key: 'valuation', label: 'Değerle', icon: '₺' },
  { key: 'region', label: 'Bölgeler', icon: '◎' },
  { key: 'saved', label: 'Portföy', icon: '☰' },
];

function Shell() {
  const insets = useSafeAreaInsets();
  const [tab, setTab] = useState<Tab>('home');
  const [valType, setValType] = useState<PropertyType>(AKTIF_TIPLER[0]);
  const [valKey, setValKey] = useState(0);
  const [regionIl, setRegionIl] = useState('İstanbul');
  const [result, setResult] = useState<ValuationResult | null>(null);
  const [saved, setSaved] = useState<ValuationResult[]>([]);

  const [dataVersion, setDataVersion] = useState(0);

  useEffect(() => {
    loadSaved().then(setSaved);
    const unsub = subscribeMarket(() => setDataVersion((v) => v + 1));
    refreshMarketData();
    return unsub;
  }, []);

  const updateSaved = useCallback((next: ValuationResult[]) => {
    setSaved(next);
    persistSaved(next);
  }, []);

  const startValuation = (t: PropertyType) => {
    setValType(t);
    setValKey((k) => k + 1);
    setResult(null);
    setTab('valuation');
  };

  // Android geri tuşu: önce sonuç ekranını kapat, sonra ana sayfaya dön.
  useEffect(() => {
    const sub = BackHandler.addEventListener('hardwareBackPress', () => {
      if (result) {
        setResult(null);
        return true;
      }
      if (tab !== 'home') {
        setTab('home');
        return true;
      }
      return false;
    });
    return () => sub.remove();
  }, [result, tab]);

  const isSaved = !!result && saved.some((s) => s.id === result.id);

  let body: React.ReactNode;
  if (result) {
    body = (
      <ResultScreen
        result={result}
        saved={isSaved}
        onSave={() => updateSaved([result, ...saved])}
        onDelete={() => {
          updateSaved(saved.filter((s) => s.id !== result.id));
          setResult(null);
          setTab('saved');
        }}
        onNew={() => startValuation(result.input.type)}
      />
    );
  } else if (tab === 'home') {
    body = (
      <HomeScreen
        onStart={startValuation}
        onOpenRegion={(il) => {
          setRegionIl(il);
          setTab('region');
        }}
        recent={saved}
        onOpenResult={setResult}
      />
    );
  } else if (tab === 'valuation') {
    body = <ValuationScreen key={valKey} initialType={valType} onResult={setResult} />;
  } else if (tab === 'region') {
    body = <RegionScreen il={regionIl} onChangeIl={setRegionIl} />;
  } else {
    body = <SavedScreen items={saved} onOpen={setResult} onNew={() => startValuation(AKTIF_TIPLER[0])} />;
  }

  return (
    <View style={[styles.root, { paddingTop: insets.top }]}>
      <StatusBar style="dark" />
      {result ? (
        <View style={styles.topBar}>
          <Pressable onPress={() => setResult(null)} hitSlop={12}>
            <Text style={styles.back}>‹ Geri</Text>
          </Pressable>
          <Text style={styles.topTitle}>Analiz Raporu</Text>
          <View style={{ width: 56 }} />
        </View>
      ) : null}
      <View style={{ flex: 1 }} key={dataVersion}>
        {body}
      </View>
      <View style={[styles.tabBar, { paddingBottom: Math.max(insets.bottom, 8) }]}>
        {TABS.map((t) => {
          const active = !result && tab === t.key;
          return (
            <Pressable
              key={t.key}
              style={styles.tab}
              accessibilityRole="tab"
              accessibilityState={{ selected: active }}
              onPress={() => {
                setResult(null);
                if (t.key === 'valuation' && tab !== 'valuation') setValKey((k) => k + 1);
                setTab(t.key);
              }}
            >
              <Text style={[styles.tabIcon, active && styles.tabActive]}>{t.icon}</Text>
              <Text style={[styles.tabLabel, active && styles.tabActive]}>{t.label}</Text>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

export default function App() {
  return (
    <SafeAreaProvider>
      <Shell />
    </SafeAreaProvider>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: colors.bg },
  topBar: {
    height: 48,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: 16,
    backgroundColor: colors.bg,
  },
  back: { color: colors.primary, fontSize: 17, fontWeight: '600', width: 56 },
  topTitle: { fontSize: 16, fontWeight: '700', color: colors.text },
  tabBar: {
    flexDirection: 'row',
    backgroundColor: colors.card,
    borderTopWidth: StyleSheet.hairlineWidth,
    borderTopColor: colors.border,
    paddingTop: 8,
  },
  tab: { flex: 1, alignItems: 'center' },
  tabIcon: { fontSize: 20, color: '#94A3B8' },
  tabLabel: { fontSize: 11, color: '#94A3B8', marginTop: 2, fontWeight: '600' },
  tabActive: { color: colors.primary },
});
