/// A workspace's look: its badge (a symbol, an image or its first letter, over its color) and the picker that edits it.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../bridge.dart';
import '../l10n/l10n.dart';
import '../model/scope.dart';
import '../theme.dart';
import 'form_kit.dart';
import 'pressable.dart';
import 'sidebar.dart';

/// The pictograms a workspace can take, by the key the core stores.
const _symbols = <String, IconData>{
  'work': Icons.work_outline,
  'home': Icons.home_outlined,
  'code': Icons.code,
  'terminal': Icons.terminal,
  'rocket': Icons.rocket_launch_outlined,
  'star': Icons.star_outline,
  'bolt': Icons.bolt,
  'cloud': Icons.cloud_outlined,
  'science': Icons.science_outlined,
  'school': Icons.school_outlined,
  'bug': Icons.bug_report_outlined,
  'build': Icons.build_outlined,
  'book': Icons.menu_book_outlined,
  'palette': Icons.palette_outlined,
  'public': Icons.public,
  'lock': Icons.lock_outline,
  'heart': Icons.favorite_border,
  'game': Icons.sports_esports_outlined,
  'pets': Icons.pets,
  'shopping': Icons.shopping_bag_outlined,
  'music': Icons.music_note_outlined,
  'camera': Icons.photo_camera_outlined,
  'coffee': Icons.coffee_outlined,
  'flag': Icons.flag_outlined,
};

/// The longest side of an imported image, in pixels: sharp on a retina rail tile, a few KB on disk.
const _imageSide = 128;
const _imageExtensions = ['png', 'jpg', 'jpeg', 'webp', 'gif'];

/// A workspace's look: its icon (or a new image not saved yet) and its color (`0xRRGGBB`).
class WorkspaceLook {
  const WorkspaceLook({this.icon, this.upload, this.color});
  WorkspaceLook.of(FfiWorkspace? ws) : this(icon: ws?.icon, color: ws?.color);
  final FfiWorkspaceIcon? icon;
  final Uint8List? upload;
  final int? color;

  WorkspaceLook withIcon(FfiWorkspaceIcon? icon) => WorkspaceLook(icon: icon, color: color);
  WorkspaceLook withUpload(Uint8List png) => WorkspaceLook(upload: png, color: color);
  WorkspaceLook withColor(int? color) => WorkspaceLook(icon: icon, upload: upload, color: color);

  bool get hasImage => upload != null || icon is FfiWorkspaceIcon_Image;

  @override
  bool operator ==(Object other) =>
      other is WorkspaceLook && other.icon == icon && identical(other.upload, upload) && other.color == color;

  @override
  int get hashCode => Object.hash(icon, upload, color);

  /// What `updateWorkspace` sends (null: the first letter).
  FfiIconChoice? get choice {
    final upload = this.upload;
    if (upload != null) return FfiIconChoice.upload(png: upload);
    return switch (icon) {
      FfiWorkspaceIcon_Symbol(:final name) => FfiIconChoice.symbol(name: name),
      FfiWorkspaceIcon_Image(:final id) => FfiIconChoice.image(id: id),
      null => null,
    };
  }
}

/// A workspace's tile: its symbol or image (transparent parts show the color), else its first letter.
class WorkspaceBadge extends StatelessWidget {
  const WorkspaceBadge(this.name, {super.key, required this.look, this.size = 30, this.radius = 8});
  final String name;
  final WorkspaceLook look;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = look.color == null ? null : rgbColor(look.color!);
    final upload = look.upload;
    final Widget? content = upload != null
        ? Image.memory(upload, width: size, height: size, fit: BoxFit.cover)
        : switch (look.icon) {
            // A missing file falls back to the letter.
            FfiWorkspaceIcon_Image(:final path) => Image.file(File(path),
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => MonogramTile(name, size: size, radius: radius, color: color)),
            FfiWorkspaceIcon_Symbol(:final name) when _symbols.containsKey(name) =>
              Icon(_symbols[name], size: size * 0.55, color: Theme.of(context).colorScheme.onPrimary),
            _ => null,
          };
    return MonogramTile(name, size: size, radius: radius, color: color, child: content);
  }
}

/// The look of a workspace being edited: a preview, then its icon and its background color.
class WorkspaceLookPicker extends StatefulWidget {
  const WorkspaceLookPicker({super.key, required this.name, required this.look, required this.onChanged});
  final String name;
  final WorkspaceLook look;
  final ValueChanged<WorkspaceLook> onChanged;

  @override
  State<WorkspaceLookPicker> createState() => _WorkspaceLookPickerState();
}

class _WorkspaceLookPickerState extends State<WorkspaceLookPicker> {
  late bool _wheel = _isCustom(widget.look.color);

  Color _wheelStart(List<Color> laneColors) => laneColors.firstOrNull ?? accent(context);

  bool _isCustom(int? color) => color != null && !AppScope.read(context).laneColors.any((c) => _rgb(c) == color);

  Future<void> _pickImage() async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: tr('Images'), extensions: _imageExtensions, uniformTypeIdentifiers: const ['public.image']),
      ],
      confirmButtonText: tr('Choose'),
    );
    if (file == null) return;
    final png = await _iconPng(await file.readAsBytes());
    if (!mounted) return;
    if (png == null) return AppScope.read(context).notify(FfiNoticeKind.error, tr("Couldn't read this image."));
    widget.onChanged(widget.look.withUpload(png));
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final icon = look.icon;
    final symbol = icon is FfiWorkspaceIcon_Symbol ? icon.name : null;
    final laneColors = AppScope.read(context).laneColors;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      WorkspaceBadge(widget.name, look: look, size: 52, radius: 14),
      const SizedBox(width: 16),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          FieldLabel(tr('Icon')),
          Wrap(spacing: 4, runSpacing: 4, children: [
            _Cell(
              label: tr('First letter'),
              selected: icon == null && look.upload == null,
              onTap: () => widget.onChanged(look.withIcon(null)),
              child: Text(monogramLetter(widget.name), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: secondary(context))),
            ),
            for (final MapEntry(key: name, value: glyph) in _symbols.entries)
              _Cell(
                selected: symbol == name,
                onTap: () => widget.onChanged(look.withIcon(FfiWorkspaceIcon.symbol(name: name))),
                child: Icon(glyph, size: 17, color: secondary(context)),
              ),
            _Cell(
              label: tr('Choose an image…'),
              selected: look.hasImage,
              onTap: _pickImage,
              child: look.hasImage
                  ? WorkspaceBadge(widget.name, look: WorkspaceLook(icon: icon, upload: look.upload), size: 32, radius: 7)
                  : Icon(Icons.add_photo_alternate_outlined, size: 17, color: secondary(context)),
            ),
          ]),
          const SizedBox(height: 14),
          FieldLabel(tr('Background color')),
          Wrap(spacing: 4, runSpacing: 4, children: [
            _Cell(
              label: tr('Automatic'),
              selected: look.color == null,
              onTap: () {
                setState(() => _wheel = false);
                widget.onChanged(look.withColor(null));
              },
              child: Icon(Icons.auto_awesome_outlined, size: 16, color: secondary(context)),
            ),
            for (final color in laneColors)
              _Cell(
                selected: !_wheel && look.color == _rgb(color),
                fill: color,
                onTap: () {
                  setState(() => _wheel = false);
                  widget.onChanged(look.withColor(_rgb(color)));
                },
              ),
            _Cell(
              label: tr('Custom color…'),
              selected: _wheel,
              onTap: () {
                setState(() => _wheel = !_wheel);
                // The wheel shows a color: opening it on "Automatic" picks that one.
                if (_wheel && look.color == null) widget.onChanged(look.withColor(_rgb(_wheelStart(laneColors))));
              },
              child: Icon(Icons.colorize_outlined, size: 16, color: secondary(context)),
            ),
          ]),
          if (_wheel)
            ColorPicker(
              color: look.color == null ? _wheelStart(laneColors) : rgbColor(look.color!),
              onColorChanged: (c) => widget.onChanged(look.withColor(_rgb(c))),
              pickersEnabled: const {ColorPickerType.wheel: true, ColorPickerType.primary: false, ColorPickerType.accent: false},
              enableShadesSelection: false,
              showColorCode: true,
              copyPasteBehavior: const ColorPickerCopyPasteBehavior(copyFormat: ColorPickerCopyFormat.numHexRRGGBB),
              colorCodeHasColor: true,
              wheelDiameter: 180,
              padding: const EdgeInsets.only(top: 12),
            ),
        ]),
      ),
    ]);
  }
}

/// One choice of the picker: a small rounded cell, ringed when selected (a tooltip when it has a `label`).
class _Cell extends StatelessWidget {
  const _Cell({this.label, required this.selected, required this.onTap, this.child, this.fill});
  final String? label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? child;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final cell = Pressable(
      onTap: onTap,
      selected: selected,
      label: label,
      radius: 8,
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: fill ?? Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? accent(context) : separator(context), width: selected ? 2 : 1),
        ),
        child: child,
      ),
    );
    return label == null ? cell : Tooltip(message: label, child: cell);
  }
}

int _rgb(Color color) => color.toARGB32() & 0xFFFFFF;

/// `bytes` decoded and scaled down to `_imageSide`, as PNG (transparency kept); null when it isn't an image.
Future<Uint8List?> _iconPng(Uint8List bytes) async {
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(buffer, getTargetSize: (width, height) {
      final scale = math.min(1.0, _imageSide / math.max(width, height));
      return ui.TargetImageSize(width: (width * scale).round(), height: (height * scale).round());
    });
    final frame = await codec.getNextFrame();
    final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    return png?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}
