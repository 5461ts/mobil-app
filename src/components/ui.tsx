import React, { useMemo, useState } from 'react';
import {
  FlatList,
  Modal,
  Pressable,
  StyleSheet,
  Switch,
  Text,
  TextInput,
  View,
  ViewStyle,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { colors, radius, space } from '../theme';

export function Card({ children, style }: { children: React.ReactNode; style?: ViewStyle }) {
  return <View style={[styles.card, style]}>{children}</View>;
}

export function SectionTitle({ children, right }: { children: React.ReactNode; right?: React.ReactNode }) {
  return (
    <View style={styles.sectionRow}>
      <Text style={styles.sectionTitle}>{children}</Text>
      {right}
    </View>
  );
}

export function Label({ children }: { children: React.ReactNode }) {
  return <Text style={styles.label}>{children}</Text>;
}

export function Button({
  title,
  onPress,
  variant = 'primary',
  disabled,
  style,
}: {
  title: string;
  onPress: () => void;
  variant?: 'primary' | 'outline' | 'danger';
  disabled?: boolean;
  style?: ViewStyle;
}) {
  const bg = variant === 'primary' ? colors.primary : variant === 'danger' ? colors.dangerSoft : 'transparent';
  const fg = variant === 'primary' ? '#fff' : variant === 'danger' ? colors.danger : colors.primary;
  return (
    <Pressable
      accessibilityRole="button"
      disabled={disabled}
      onPress={onPress}
      style={({ pressed }) => [
        styles.button,
        { backgroundColor: bg, opacity: disabled ? 0.45 : pressed ? 0.85 : 1 },
        variant === 'outline' && { borderWidth: 1.5, borderColor: colors.primary },
        style,
      ]}
    >
      <Text style={[styles.buttonText, { color: fg }]}>{title}</Text>
    </Pressable>
  );
}

export function Chips<T extends string>({
  options,
  value,
  onChange,
}: {
  options: { value: T; label: string }[];
  value: T | undefined;
  onChange: (v: T) => void;
}) {
  return (
    <View style={styles.chips}>
      {options.map((o) => {
        const active = o.value === value;
        return (
          <Pressable
            key={o.value}
            onPress={() => onChange(o.value)}
            style={[styles.chip, active && styles.chipActive]}
            accessibilityState={{ selected: active }}
          >
            <Text style={[styles.chipText, active && styles.chipTextActive]}>{o.label}</Text>
          </Pressable>
        );
      })}
    </View>
  );
}

export function NumberField({
  value,
  onChange,
  placeholder,
  suffix,
}: {
  value: number | undefined;
  onChange: (n: number | undefined) => void;
  placeholder?: string;
  suffix?: string;
}) {
  const [text, setText] = useState(value != null ? String(value) : '');
  return (
    <View style={styles.inputWrap}>
      <TextInput
        style={styles.input}
        keyboardType="decimal-pad"
        placeholder={placeholder}
        placeholderTextColor="#94A3B8"
        value={text}
        onChangeText={(t) => {
          const clean = t.replace(/[^0-9.,]/g, '');
          setText(clean);
          const n = parseFloat(clean.replace(',', '.'));
          onChange(Number.isFinite(n) ? n : undefined);
        }}
      />
      {suffix ? <Text style={styles.suffix}>{suffix}</Text> : null}
    </View>
  );
}

export function TextField({
  value,
  onChange,
  placeholder,
}: {
  value: string | undefined;
  onChange: (s: string) => void;
  placeholder?: string;
}) {
  return (
    <View style={styles.inputWrap}>
      <TextInput
        style={styles.input}
        placeholder={placeholder}
        placeholderTextColor="#94A3B8"
        value={value ?? ''}
        onChangeText={onChange}
      />
    </View>
  );
}

export function ToggleRow({
  label,
  value,
  onChange,
}: {
  label: string;
  value: boolean | undefined;
  onChange: (v: boolean) => void;
}) {
  return (
    <View style={styles.toggleRow}>
      <Text style={styles.toggleLabel}>{label}</Text>
      <Switch
        value={!!value}
        onValueChange={onChange}
        trackColor={{ true: colors.primary, false: '#CBD5E1' }}
        thumbColor="#fff"
      />
    </View>
  );
}

/** Aranabilir seçim listesi (il / ilçe) */
export function SelectField({
  label,
  value,
  options,
  onChange,
  placeholder,
  disabled,
}: {
  label: string;
  value?: string;
  options: string[];
  onChange: (v: string) => void;
  placeholder?: string;
  disabled?: boolean;
}) {
  const [open, setOpen] = useState(false);
  const [q, setQ] = useState('');
  const insets = useSafeAreaInsets();
  const filtered = useMemo(() => {
    const k = q.trim().toLocaleLowerCase('tr');
    return k ? options.filter((o) => o.toLocaleLowerCase('tr').includes(k)) : options;
  }, [q, options]);

  return (
    <>
      <Pressable
        disabled={disabled}
        onPress={() => setOpen(true)}
        style={[styles.inputWrap, styles.select, disabled && { opacity: 0.5 }]}
      >
        <Text style={[styles.input, !value && { color: '#94A3B8' }]} numberOfLines={1}>
          {value || placeholder || 'Seçiniz'}
        </Text>
        <Text style={styles.suffix}>▾</Text>
      </Pressable>
      <Modal visible={open} animationType="slide" onRequestClose={() => setOpen(false)}>
        <View style={[styles.modal, { paddingTop: insets.top + 8, paddingBottom: insets.bottom }]}>
          <View style={styles.modalHeader}>
            <Text style={styles.modalTitle}>{label}</Text>
            <Pressable onPress={() => setOpen(false)} hitSlop={12}>
              <Text style={styles.modalClose}>Kapat</Text>
            </Pressable>
          </View>
          <View style={[styles.inputWrap, { marginHorizontal: 16, marginBottom: 8 }]}>
            <TextInput
              style={styles.input}
              placeholder="Ara..."
              placeholderTextColor="#94A3B8"
              value={q}
              onChangeText={setQ}
              autoFocus
            />
          </View>
          <FlatList
            data={filtered}
            keyExtractor={(x) => x}
            keyboardShouldPersistTaps="handled"
            renderItem={({ item }) => (
              <Pressable
                style={({ pressed }) => [styles.option, pressed && { backgroundColor: colors.primarySoft }]}
                onPress={() => {
                  onChange(item);
                  setQ('');
                  setOpen(false);
                }}
              >
                <Text style={[styles.optionText, item === value && { color: colors.primary, fontWeight: '700' }]}>
                  {item}
                </Text>
                {item === value ? <Text style={{ color: colors.primary }}>✓</Text> : null}
              </Pressable>
            )}
          />
        </View>
      </Modal>
    </>
  );
}

export function Stat({
  label,
  value,
  sub,
  tone,
  compact,
}: {
  label: string;
  value: string;
  sub?: string;
  tone?: 'up' | 'down';
  /** Üçlü satırlar için daha küçük yazı */
  compact?: boolean;
}) {
  return (
    <View style={[styles.stat, compact && { padding: 10 }]}>
      <Text style={styles.statLabel}>{label}</Text>
      <Text style={[styles.statValue, compact && styles.statValueCompact]} numberOfLines={1} adjustsFontSizeToFit>
        {value}
      </Text>
      {sub ? (
        <Text style={[styles.statSub, tone === 'up' && { color: colors.success }, tone === 'down' && { color: colors.danger }]}>
          {sub}
        </Text>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  card: {
    backgroundColor: colors.card,
    borderRadius: radius.lg,
    padding: space(4),
    marginBottom: space(3),
    shadowColor: '#0F172A',
    shadowOpacity: 0.06,
    shadowRadius: 12,
    shadowOffset: { width: 0, height: 4 },
    elevation: 2,
  },
  sectionRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', marginBottom: space(3) },
  sectionTitle: { fontSize: 17, fontWeight: '700', color: colors.text },
  label: { fontSize: 13, fontWeight: '600', color: colors.muted, marginBottom: 6, marginTop: 12 },
  button: { height: 50, borderRadius: radius.md, alignItems: 'center', justifyContent: 'center', paddingHorizontal: 18 },
  buttonText: { fontSize: 16, fontWeight: '700' },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  chip: {
    paddingHorizontal: 14,
    paddingVertical: 8,
    borderRadius: 999,
    backgroundColor: '#F1F5F9',
    borderWidth: 1,
    borderColor: colors.border,
  },
  chipActive: { backgroundColor: colors.primarySoft, borderColor: colors.primary },
  chipText: { color: colors.text, fontSize: 14 },
  chipTextActive: { color: colors.primaryDark, fontWeight: '700' },
  inputWrap: {
    flexDirection: 'row',
    alignItems: 'center',
    backgroundColor: '#F8FAFC',
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: radius.md,
    paddingHorizontal: 12,
    height: 48,
  },
  select: {},
  input: { flex: 1, fontSize: 16, color: colors.text },
  suffix: { color: colors.muted, fontSize: 14, marginLeft: 8 },
  toggleRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingVertical: 8,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: colors.border,
  },
  toggleLabel: { fontSize: 15, color: colors.text },
  modal: { flex: 1, backgroundColor: colors.card },
  modalHeader: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingHorizontal: 16,
    paddingBottom: 12,
  },
  modalTitle: { fontSize: 20, fontWeight: '700', color: colors.text },
  modalClose: { color: colors.primary, fontSize: 16, fontWeight: '600' },
  option: {
    paddingHorizontal: 20,
    paddingVertical: 14,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: colors.border,
    flexDirection: 'row',
    justifyContent: 'space-between',
  },
  optionText: { fontSize: 16, color: colors.text },
  stat: { flex: 1, backgroundColor: '#F8FAFC', borderRadius: radius.md, padding: 12 },
  statLabel: { fontSize: 12, color: colors.muted, marginBottom: 4 },
  statValue: { fontSize: 17, fontWeight: '800', color: colors.text },
  statValueCompact: { fontSize: 14 },
  statSub: { fontSize: 12, color: colors.muted, marginTop: 2 },
});
