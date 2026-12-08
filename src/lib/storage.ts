import AsyncStorage from '@react-native-async-storage/async-storage';
import type { ValuationResult } from '../engine/valuation';

const KEY = 'degerim:analizler:v1';

export async function loadSaved(): Promise<ValuationResult[]> {
  try {
    const raw = await AsyncStorage.getItem(KEY);
    return raw ? (JSON.parse(raw) as ValuationResult[]) : [];
  } catch {
    return [];
  }
}

export async function persistSaved(list: ValuationResult[]): Promise<void> {
  try {
    await AsyncStorage.setItem(KEY, JSON.stringify(list));
  } catch {
    // depolama hatası uygulamayı durdurmamalı
  }
}
