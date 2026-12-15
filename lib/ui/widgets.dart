import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Makes the active palette available to every widget without threading it
/// through constructors.
class Pal extends InheritedWidget {
  const Pal({super.key, required this.p, required super.child});

  final Palette p;

  static Palette of(BuildContext context) {
    final Pal? w = context.dependOnInheritedWidgetOfExactType<Pal>();
    return w?.p ?? kMidnight;
  }

  @override
  bool updateShouldNotify(Pal oldWidget) => oldWidget.p != p;
}

/// Small rounded label used for counts and states.
class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    this.color,
    this.background,
    this.bold = false,
    this.fontSize = 10.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
  });

  final String text;
  final Color? color;
  final Color? background;
  final bool bold;
  final double fontSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background ?? p.surface2,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.line),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color ?? p.text2,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          height: 1.1,
        ),
      ),
    );
  }
}

/// Circular tappable icon used in the composer and the top bar.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 40,
    this.iconSize = 20,
    this.background,
    this.color,
    this.border,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? background;
  final Color? color;
  final Color? border;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    final Widget button = Material(
      color: background ?? Colors.transparent,
      shape: CircleBorder(side: BorderSide(color: border ?? Colors.transparent)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: iconSize, color: color ?? p.text2),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// One row inside a settings group.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.icon,
    required this.label,
    this.desc,
    this.value,
    this.onTap,
    this.chevron = true,
    this.danger = false,
    this.trailing,
  });

  final String icon;
  final String label;
  final String? desc;
  final String? value;
  final VoidCallback? onTap;
  final bool chevron;
  final bool danger;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 26,
              child: Text(icon, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(
                      color: danger ? kDanger : p.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  if (desc != null && desc!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        desc!,
                        style: TextStyle(color: p.muted2, fontSize: 10.5, height: 1.3),
                      ),
                    ),
                ],
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: Text(value!, style: TextStyle(color: p.muted2, fontSize: 11.5)),
              ),
            ?trailing,
            if (chevron)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: Icon(Icons.chevron_right, size: 18, color: p.muted2),
              ),
          ],
        ),
      ),
    );
  }
}

/// Rounded container that holds a settings group.
class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.children, this.title});

  final List<Widget> children;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Padding(
          padding: const EdgeInsetsDirectional.only(start: 14),
          child: Container(height: 1, color: p.line),
        ));
      }
      rows.add(children[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (title != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, bottom: 7, top: 4),
            child: Text(
              title!,
              style: TextStyle(
                color: p.muted2,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: rows),
        ),
      ],
    );
  }
}

/// Primary (brand filled) button.
class BrandButton extends StatelessWidget {
  const BrandButton({super.key, required this.label, this.onTap, this.height = 50});

  final String label;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Material(
        color: p.brand,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: p.onBrand,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary (outlined) button.
class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, this.onTap, this.height = 48});

  final String label;
  final VoidCallback? onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Material(
        color: p.surface2,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.line2),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(color: p.text, fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded text field styled for both themes.
class AppField extends StatelessWidget {
  const AppField({
    super.key,
    required this.controller,
    this.hint,
    this.obscure = false,
    this.maxLines = 1,
    this.minLines = 1,
    this.keyboard,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.fontSize = 15,
    this.prefixIcon,
    this.suffix,
    this.readOnly = false,
    this.onTap,
  });

  final TextEditingController controller;
  final String? hint;
  final bool obscure;
  final int maxLines;
  final int minLines;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final double fontSize;
  final Widget? prefixIcon;
  final Widget? suffix;
  final bool readOnly;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return TextField(
      controller: controller,
      obscureText: obscure,
      maxLines: obscure ? 1 : maxLines,
      minLines: obscure ? 1 : minLines,
      keyboardType: keyboard,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      autofocus: autofocus,
      readOnly: readOnly,
      onTap: onTap,
      textAlignVertical: TextAlignVertical.center,
      cursorColor: p.brand,
      style: TextStyle(color: p.text, fontSize: fontSize),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: p.muted2, fontSize: fontSize - 1),
        filled: true,
        fillColor: p.surface2,
        prefixIcon: prefixIcon,
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.brand, width: 1.4),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

/// Centred icon + title + description used by the empty states.
class EmptyHint extends StatelessWidget {
  const EmptyHint({
    super.key,
    required this.emoji,
    required this.title,
    required this.body,
  });

  final String emoji;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final Palette p = Pal.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: p.surface2,
                shape: BoxShape.circle,
                border: Border.all(color: p.line2),
              ),
              alignment: Alignment.center,
              child: Text(emoji, style: const TextStyle(fontSize: 36)),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.text, fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 9),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted2, fontSize: 12.5, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
