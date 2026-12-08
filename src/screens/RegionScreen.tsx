import React, { useMemo, useState } from 'react';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { BarList, ColumnChart } from '../components/charts';
import { Card, Chips, SectionTitle, SelectField, Stat } from '../components/ui';
import { KONUT_AKTIF } from '../config';
import { District, getProvinces, priceHistory, provinceAverage, regionKfe } from '../data/locations';
import { sayi } from '../lib/format';
import { colors, typeColors } from '../theme';

type Metric = 'konut' | 'arsa' | 'tarla';
const METRIC_LABEL: Record<Metric, string> = { konut: 'Konut', arsa: 'Arsa', tarla: 'Tarla' };
const METRICS: Metric[] = KONUT_AKTIF ? ['konut', 'arsa', 'tarla'] : ['arsa', 'tarla'];
const METRIC_COLOR: Record<Metric, string> = { konut: typeColors.daire, arsa: typeColors.arsa, tarla: typeColors.tarla };

export default function RegionScreen({ il, onChangeIl }: { il: string; onChangeIl: (il: string) => void }) {
  const [metric, setMetric] = useState<Metric>(METRICS[0]);
  const [ilce, setIlce] = useState<string | undefined>();
  const province = getProvinces().find((p) => p.name === il) ?? getProvinces()[0];
  const selected: District | undefined = province.districts.find((d) => d.name === ilce);

  const sorted = useMemo(
    () => [...province.districts].sort((a, b) => b[metric] - a[metric]).map((d) => ({ label: d.name, value: d[metric], sub: `%${sayi(d.trend, 1)}` })),
    [province, metric],
  );

  const ranking = useMemo(
    () =>
      getProvinces().map((p) => ({ label: p.name, value: provinceAverage(p, metric) }))
        .sort((a, b) => b.value - a.value)
        .slice(0, 8),
    [metric],
  );

  // İl ortalaması için 6 yıllık seri: TCMB KFE bölge endeksi varsa ona, yoksa trende dayanır
  const trend = provinceAverage(province, 'trend');
  const bolge = province.districts[0]?.bolge;
  const kfe = regionKfe(bolge);
  const hist = priceHistory(provinceAverage(province, metric), bolge, trend);
  const history = hist.data.map((h) => ({ label: `'${String(h.yil).slice(2)}`, value: h.deger }));

  return (
    <ScrollView contentContainerStyle={styles.content}>
      <Text style={styles.h1}>Bölge Analizi</Text>
      <Text style={styles.lead}>İl ve ilçe bazında m² fiyatları, değişim oranları ve kira getirileri.</Text>

      <Card>
        <SelectField
          label="İl seçin"
          value={province.name}
          options={getProvinces().map((p) => p.name)}
          onChange={(v) => {
            onChangeIl(v);
            setIlce(undefined);
          }}
        />
        <View style={{ height: 12 }} />
        <Chips
          options={METRICS.map((m) => ({ value: m, label: METRIC_LABEL[m] }))}
          value={metric}
          onChange={setMetric}
        />
        <View style={[styles.stats, { marginTop: 14 }]}>
          <Stat label={`${METRIC_LABEL[metric]} ort.`} value={`${sayi(provinceAverage(province, metric))} ₺/m²`} />
          <Stat
            label="Yıllık değişim"
            value={`%${sayi(kfe?.annualChange ?? trend, 1)}`}
            tone="up"
            sub={kfe ? `TCMB KFE · ${bolge} · ${kfe.lastPeriod}` : 'tahmini, ilçe ortalaması'}
          />
        </View>
      </Card>

      <Card>
        <SectionTitle>{province.name} · {METRIC_LABEL[metric]} fiyat endeksi</SectionTitle>
        <ColumnChart
          data={history}
          format={(n) => (n >= 1000 ? `${Math.round(n / 1000)}B` : String(Math.round(n)))}
          color={METRIC_COLOR[metric]}
        />
        <Text style={styles.small}>
          {hist.kaynak === 'kfe'
            ? `₺/m². Geçmiş yıllar TCMB Konut Fiyat Endeksi (${bolge}) ile hesaplandı; her yılın son ayı.`
            : '₺/m², bölge trendinden türetilmiş yaklaşık endeks (TCMB verisi henüz yüklenmedi).'}
        </Text>
      </Card>

      <Card>
        <SectionTitle>İlçelere göre {METRIC_LABEL[metric].toLocaleLowerCase('tr')} m² fiyatı</SectionTitle>
        <BarList data={sorted} format={(n) => `${sayi(n)} ₺`} color={METRIC_COLOR[metric]} highlight={ilce} />
        <View style={{ height: 14 }} />
        <SelectField
          label="İlçe detayı"
          value={ilce}
          options={province.districts.map((d) => d.name)}
          onChange={setIlce}
          placeholder="İlçe detayını görmek için seçin"
        />
        {selected ? (
          <View style={{ marginTop: 12, gap: 10 }}>
            <View style={styles.stats}>
              {KONUT_AKTIF ? <Stat compact label="Konut" value={`${sayi(selected.konut)} ₺`} sub="₺/m²" /> : null}
              <Stat compact label="Arsa" value={`${sayi(selected.arsa)} ₺`} sub="₺/m²" />
              <Stat compact label="Tarla" value={`${sayi(selected.tarla)} ₺`} sub="₺/m²" />
            </View>
            <View style={styles.stats}>
              <Stat compact label="12 ay değişim" value={`%${sayi(selected.trend, 1)}`} tone="up" sub={selected.trendKaynagi === 'kfe' ? 'TCMB KFE' : 'tahmini'} />
              {KONUT_AKTIF ? (
                <>
                  <Stat compact label="Kira getirisi" value={`%${sayi(selected.kiraGetirisi, 1)}`} />
                  <Stat compact label="Amortisman" value={`${sayi(100 / selected.kiraGetirisi, 1)} yıl`} />
                </>
              ) : null}
            </View>
            {KONUT_AKTIF ? (
              <Text style={styles.small}>
                100 m² ortalama daire ≈ {sayi(selected.konut * 100)} ₺ · aylık kira ≈{' '}
                {sayi((selected.konut * 100 * selected.kiraGetirisi) / 100 / 12)} ₺
              </Text>
            ) : null}
            <Text style={styles.small}>
              Fiyat kaynağı: {selected.kaynak === 'ornek-tahmin' ? 'örnek tahmin (doğrulanmamış)' : selected.kaynak}
              {selected.emsal && Object.keys(selected.emsal).length
                ? ` (${Object.entries(selected.emsal).map(([k, v]) => `${k} ${v}`).join(', ')})`
                : ''}
              {selected.veriTarihi ? ` · ${selected.veriTarihi}` : ''}
            </Text>
          </View>
        ) : null}
      </Card>

      <Card>
        <SectionTitle>İllere göre ortalama ({METRIC_LABEL[metric]})</SectionTitle>
        <BarList data={ranking} format={(n) => `${sayi(n)} ₺`} highlight={province.name} color={colors.navy} />
      </Card>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  content: { padding: 16, paddingBottom: 40 },
  h1: { fontSize: 26, fontWeight: '800', color: colors.text },
  lead: { fontSize: 14, color: colors.muted, marginTop: 4, marginBottom: 16 },
  stats: { flexDirection: 'row', gap: 10 },
  small: { fontSize: 12, color: colors.muted, marginTop: 8 },
});
