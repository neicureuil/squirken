/// The pieces every modal is built from, so sheets, confirmations and
/// Settings share one look: buttons, the icon tile of a modal header,
/// labelled fields, section headers and grouped setting rows.
library;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'pressable.dart';

/// A modal / form button: outlined (secondary), filled accent (primary) or
/// filled red (destructive). Disabled when `onPressed` is null.
class ModalButton extends StatelessWidget {
  const ModalButton(this.label, {super.key, required this.onPressed, this.icon, this.iconOnly = false})
      : assert(!iconOnly || icon != null),
        _kind = _Kind.secondary;
  const ModalButton.primary(this.label, {super.key, required this.onPressed, this.icon})
      : _kind = _Kind.primary,
        iconOnly = false;
  const ModalButton.destructive(this.label, {super.key, required this.onPressed, this.icon})
      : _kind = _Kind.destructive,
        iconOnly = false;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final _Kind _kind;

  /// Shows the icon alone, the label becoming its tooltip.
  final bool iconOnly;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filled = _kind != _Kind.secondary;
    final bg = switch (_kind) {
      _Kind.primary => accent(context),
      _Kind.destructive => Palette.remove,
      _Kind.secondary => scheme.surface,
    };
    final fg = filled ? scheme.onPrimary : scheme.onSurface;
    final button = Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: filled ? BorderSide.none : BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          // Sized to its label (no alignment: a Container with one expands).
          child: Container(
            height: 32,
            padding: EdgeInsets.symmetric(horizontal: iconOnly ? 9 : 14),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) Icon(icon, size: 15, color: fg),
              if (!iconOnly) ...[
                if (icon != null) const SizedBox(width: 6),
                Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: fg)),
              ],
            ]),
          ),
        ),
      ),
    );
    return iconOnly ? Tooltip(message: label, child: button) : button;
  }
}

enum _Kind { secondary, primary, destructive }

/// The tinted square icon at the head of a modal.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, required this.color, this.size = 36});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Icon(icon, size: size * 0.5, color: color),
      );
}

/// A small round close (×) button.
class CloseButtonSmall extends StatelessWidget {
  const CloseButtonSmall({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: MaterialLocalizations.of(context).closeButtonTooltip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(Icons.close, size: 17, color: secondary(context)),
          ),
        ),
      );
}

/// The label over a field ("Name", "Server URL").
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 6),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: secondary(context))),
      );
}

/// The decoration of every text field in a modal: filled, rounded, hairline
/// border, accent ring when focused.
InputDecoration fieldDecoration(BuildContext context, {String? hint, IconData? icon}) {
  final scheme = Theme.of(context).colorScheme;
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    isDense: true,
    hintText: hint,
    hintStyle: TextStyle(color: scheme.outline, fontSize: 13),
    filled: true,
    fillColor: scheme.surfaceContainerLow,
    prefixIcon: icon == null ? null : Icon(icon, size: 16, color: scheme.outline),
    prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 20),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    enabledBorder: border(scheme.outlineVariant),
    disabledBorder: border(scheme.outlineVariant),
    focusedBorder: border(accent(context), 1.6),
    border: border(scheme.outlineVariant),
  );
}

/// A section title in small spaced capitals ("THEME", "ACCOUNTS").
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Row(children: [
          Text(
            text.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
          const Spacer(),
          ?trailing,
        ]),
      );
}

/// A rounded group of rows separated by hairlines (System Settings style).
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children, this.footer});
  final List<Widget> children;

  /// A note under the card.
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 14, endIndent: 14, color: scheme.outlineVariant),
            children[i],
          ],
        ]),
      ),
      if (footer != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(footer!, style: TextStyle(fontSize: 11.5, height: 1.4, color: secondary(context))),
        ),
    ]);
  }
}

/// One row of a `SettingsCard`: title (and a dimmer description) on the
/// left, its control on the right.
class SettingsRow extends StatelessWidget {
  const SettingsRow({super.key, required this.title, this.subtitle, this.trailing, this.leading});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: TextStyle(fontSize: 11.5, height: 1.35, color: secondary(context))),
                ],
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ]),
        ),
      );
}

/// A compact segmented choice (theme, provider, layout): a raised track,
/// the selected segment on the surface.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice(
      {super.key, required this.options, required this.selected, required this.onChanged, this.expand = false});
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Fill the whole width, each segment in proportion to its label, rather than hug the labels.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [
        for (final (value, label) in options) _segment(context, value, label),
      ]),
    );
  }

  Widget _segment(BuildContext context, T value, String label) {
    final scheme = Theme.of(context).colorScheme;
    final segment = Pressable(
      onTap: () => onChanged(value),
      selected: value == selected,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: value == selected
            ? BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 3, offset: Offset(0, 1))],
              )
            : null,
        alignment: expand ? Alignment.center : null,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: value == selected ? scheme.onSurface : secondary(context),
          ),
        ),
      ),
    );
    return expand ? Expanded(flex: label.length + 4, child: segment) : segment;
  }
}
