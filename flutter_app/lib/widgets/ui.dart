import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(18)});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: padding,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.border, width: 0.9),
          boxShadow: AppShadows.card,
        ),
        child: child,
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 18,
              margin: const EdgeInsets.only(right: 9),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: AppColors.text,
                ),
              ),
            ),
          ],
        ),
      );
}

class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 7),
        child: Text(
          text,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: -0.1, color: AppColors.muted),
        ),
      );
}

class PageHeader extends StatelessWidget {
  final String title;
  final String lead;
  const PageHeader(this.title, this.lead, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18, top: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.7,
                height: 1.15,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 5),
            Text(lead, style: const TextStyle(fontSize: 14, height: 1.35, color: AppColors.muted)),
          ],
        ),
      );
}

enum ButtonKind { primary, outline, danger }

class AppButton extends StatelessWidget {
  final String title;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  const AppButton(this.title, {super.key, this.onPressed, this.kind = ButtonKind.primary});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(15));
    const size = Size.fromHeight(52);
    // Yazı tipi temadan (Android'de Roboto, iOS'ta sistem yazı tipi).
    final text = TextStyle(
      fontFamily: Theme.of(context).textTheme.labelLarge?.fontFamily,
      fontSize: 15.5,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.1,
    );
    return switch (kind) {
      ButtonKind.primary => FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            minimumSize: size,
            shape: shape,
            elevation: onPressed == null ? 0 : 2,
            shadowColor: AppColors.primary.withValues(alpha: 0.35),
            backgroundColor: AppColors.primary,
            disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.4),
            disabledForegroundColor: Colors.white,
            textStyle: text,
          ),
          child: Text(title),
        ),
      ButtonKind.outline => OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: size,
            shape: shape,
            backgroundColor: AppColors.card,
            foregroundColor: AppColors.primaryDark,
            side: const BorderSide(color: AppColors.primary, width: 1.4),
            textStyle: text,
          ),
          child: Text(title),
        ),
      ButtonKind.danger => FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            minimumSize: size,
            shape: shape,
            elevation: 0,
            backgroundColor: AppColors.dangerSoft,
            foregroundColor: AppColors.danger,
            textStyle: text,
          ),
          child: Text(title),
        ),
    };
  }
}

/// Seçim çipleri
class ChoiceChips extends StatelessWidget {
  final List<(String, String)> options; // (değer, etiket)
  final String value;
  final ValueChanged<String> onChanged;
  const ChoiceChips({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (v, label) in options)
            _Chip(label: label, active: v == value, onTap: () => onChanged(v)),
        ],
      );
}

class _Chip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color? activeColor;
  const _Chip({required this.label, required this.active, required this.onTap, this.activeColor});

  @override
  Widget build(BuildContext context) {
    final c = activeColor;
    return Semantics(
      button: true,
      selected: active,
      child: Material(
        color: active ? (c ?? AppColors.primarySoft) : AppColors.field,
        elevation: active ? 1 : 0,
        shadowColor: (c ?? AppColors.primary).withValues(alpha: 0.25),
        shape: StadiumBorder(
          side: BorderSide(
            color: active ? (c ?? AppColors.primary) : AppColors.border,
            width: active ? 1.4 : 1,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9.5),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                color: active ? (c != null ? Colors.white : AppColors.primaryDark) : AppColors.text,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Renkli seçim butonları (gayrimenkul tipi gibi)
class ColorChips<T> extends StatelessWidget {
  final List<(T, String, Color)> options;
  final T value;
  final ValueChanged<T> onChanged;
  const ColorChips({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (v, label, color) in options)
            _Chip(label: label, active: v == value, activeColor: color, onTap: () => onChanged(v)),
        ],
      );
}

InputDecoration _fieldDecoration({String? hint, String? suffix}) => InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
      suffixText: suffix,
      suffixStyle: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
      filled: true,
      fillColor: AppColors.field,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );

class NumberField extends StatelessWidget {
  final double? initial;
  final ValueChanged<double?> onChanged;
  final String? suffix;
  final String? hint;
  /// Ekran okuyucular için alan adı (değer doluyken de okunur)
  final String? label;
  const NumberField({super.key, this.initial, required this.onChanged, this.suffix, this.hint, this.label});

  @override
  Widget build(BuildContext context) =>
      label == null ? _field() : MergeSemantics(child: Semantics(label: label, child: _field()));

  Widget _field() => TextFormField(
        initialValue: initial == null ? '' : (initial! % 1 == 0 ? initial!.toInt().toString() : initial.toString()),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        style: const TextStyle(fontSize: 16, color: AppColors.text),
        decoration: _fieldDecoration(hint: hint, suffix: suffix),
        onChanged: (t) => onChanged(double.tryParse(t.replaceAll(',', '.'))),
      );
}

class AppTextField extends StatelessWidget {
  final String? initial;
  final ValueChanged<String> onChanged;
  final String? hint;
  final String? label;
  const AppTextField({super.key, this.initial, required this.onChanged, this.hint, this.label});

  @override
  Widget build(BuildContext context) =>
      label == null ? _field() : MergeSemantics(child: Semantics(label: label, child: _field()));

  Widget _field() => TextFormField(
        initialValue: initial,
        style: const TextStyle(fontSize: 16, color: AppColors.text),
        decoration: _fieldDecoration(hint: hint),
        onChanged: onChanged,
      );
}

class ToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const ToggleRow({super.key, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border, width: 0.5))),
        // Beyaz kartın üstünde dokunma efekti görünsün diye kendi (saydam) Material katmanı
        child: Material(
          type: MaterialType.transparency,
          child: SwitchListTile.adaptive(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(label, style: const TextStyle(fontSize: 15, color: AppColors.text)),
            value: value,
            onChanged: onChanged,
          ),
        ),
      );
}

/// Aranabilir seçim alanı (il / ilçe). Dokununca tam ekran arama listesi açılır.
class SelectField extends StatelessWidget {
  final String title;
  final String? value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final String placeholder;
  final bool enabled;
  const SelectField({
    super.key,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder = 'Seçiniz',
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final empty = value == null || value!.isEmpty;
    // Kendi erişilebilirlik düğümü: çevresindeki metinlerle birleşmesin
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      child: _body(context, empty),
    );
  }

  Widget _body(BuildContext context, bool empty) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: AppColors.field,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: !enabled
              ? null
              : () async {
                  final picked = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      fullscreenDialog: true,
                      builder: (_) => _SearchList(title: title, options: options, selected: value),
                    ),
                  );
                  if (picked != null) onChanged(picked);
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    empty ? placeholder : value!,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: empty ? FontWeight.w400 : FontWeight.w600,
                      color: empty ? const Color(0xFF94A3B8) : AppColors.text,
                    ),
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchList extends StatefulWidget {
  final String title;
  final List<String> options;
  final String? selected;
  const _SearchList({required this.title, required this.options, this.selected});

  @override
  State<_SearchList> createState() => _SearchListState();
}

class _SearchListState extends State<_SearchList> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final k = trLower(q.trim());
    final list = k.isEmpty ? widget.options : widget.options.where((o) => trLower(o).contains(k)).toList();
    return Scaffold(
      backgroundColor: AppColors.card,
      appBar: AppBar(title: Text(widget.title), backgroundColor: AppColors.card),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              autofocus: true,
              decoration: _fieldDecoration(hint: 'Ara...').copyWith(prefixIcon: const Icon(Icons.search)),
              onChanged: (t) => setState(() => q = t),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const Center(child: Text('Sonuç yok', style: TextStyle(color: AppColors.muted)))
                : ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (_, i) {
                      final o = list[i];
                      final sel = o == widget.selected;
                      return ListTile(
                        title: Text(
                          o,
                          style: TextStyle(
                            color: sel ? AppColors.primary : AppColors.text,
                            fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                        trailing: sel ? const Icon(Icons.check, color: AppColors.primary) : null,
                        onTap: () => Navigator.of(context).pop(o),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class Stat extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  final Color? subColor;
  final bool compact;
  const Stat({super.key, required this.label, required this.value, this.sub, this.subColor, this.compact = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(compact ? 11 : 14),
        decoration: BoxDecoration(
          color: AppColors.field,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.border, width: 0.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted)),
            const SizedBox(height: 5),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  fontSize: compact ? 15.5 : 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: AppColors.text,
                ),
              ),
            ),
            if (sub != null) ...[
              const SizedBox(height: 3),
              Text(sub!, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: subColor ?? AppColors.muted)),
            ],
          ],
        ),
      );
}

/// Eşit genişlikte istatistik satırı
class StatRow extends StatelessWidget {
  final List<Widget> children;
  const StatRow(this.children, {super.key});

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: children[i]),
            ],
          ],
        ),
      );
}

const smallText = TextStyle(fontSize: 12, color: AppColors.muted);

/// Türkçe kurallarına uygun küçük harf (İ→i, I→ı); arama için.
String trLower(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

/// Üstten açılan sayfaların kaydırılan içerik boşluğu: çentik, yan kenarlar ve
/// iPhone'un alttaki çizgisi (ana ekran göstergesi) hesaba katılır; son satır onun altına girmez.
EdgeInsets sayfaBoslugu(BuildContext context, {double yatay = 16, double ust = 16, double alt = 16}) {
  final p = MediaQuery.paddingOf(context);
  return EdgeInsets.fromLTRB(yatay + p.left, ust, yatay + p.right, alt + p.bottom);
}
