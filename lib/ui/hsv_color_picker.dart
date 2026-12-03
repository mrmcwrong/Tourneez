import 'package:flutter/material.dart';

/// Swatch button. The editor opens in its own dialog so the parent sheet
/// does not rebuild (and go blank) while the color is dragged.
class HsvColorPicker extends StatelessWidget {
  const HsvColorPicker({
    super.key,
    required this.colorArgb,
    required this.onChanged,
    this.label = 'Color',
  });

  final int colorArgb;
  final ValueChanged<int> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: () async {
          final picked = await showDialog<int>(
            context: context,
            useRootNavigator: true,
            builder: (ctx) => _KitColorDialog(label: label, initial: colorArgb),
          );
          if (picked != null) onChanged(picked);
        },
        icon: CircleAvatar(radius: 10, backgroundColor: Color(colorArgb)),
        label: Text(label),
      ),
    );
  }
}

class _KitColorDialog extends StatefulWidget {
  const _KitColorDialog({required this.label, required this.initial});

  final String label;
  final int initial;

  @override
  State<_KitColorDialog> createState() => _KitColorDialogState();
}

class _KitColorDialogState extends State<_KitColorDialog> {
  late HSVColor _hsv;
  late final TextEditingController _hex;
  final _hexFocus = FocusNode();
  var _disposed = false;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(Color(widget.initial));
    _hex = TextEditingController(text: _hexText(_hsv));
  }

  @override
  void dispose() {
    _disposed = true;
    _hex.dispose();
    _hexFocus.dispose();
    super.dispose();
  }

  void _commit(HSVColor next) {
    if (!mounted || _disposed) return;
    setState(() => _hsv = next);
    if (_hexFocus.hasFocus) return;
    final text = _hexText(next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _disposed || _hexFocus.hasFocus || _hex.text == text) {
        return;
      }
      _hex.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = _hsv.toColor();
    return AlertDialog(
      title: Text(widget.label),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 168,
              child: Row(
                children: [
                  Expanded(flex: 2, child: ColoredBox(color: selected)),
                  Expanded(
                    flex: 5,
                    child: _SaturationSquare(
                      hsv: _hsv,
                      onChanged: (saturation, value) {
                        _commit(
                          _hsv.withSaturation(saturation).withValue(value),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _HueSlider(
              hue: _hsv.hue,
              onChanged: (hue) => _commit(_hsv.withHue(hue)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _hex,
              focusNode: _hexFocus,
              textAlign: TextAlign.center,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'HEX',
                floatingLabelAlignment: FloatingLabelAlignment.center,
                hintText: '#449441',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (value) {
                final parsed = _parseHex(value);
                if (parsed == null) return;
                setState(() {
                  _hsv = HSVColor.fromColor(Color(parsed));
                });
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _hsv.toColor().toARGB32()),
          child: const Text('Use color'),
        ),
      ],
    );
  }
}

class _SaturationSquare extends StatelessWidget {
  const _SaturationSquare({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final void Function(double saturation, double value) onChanged;

  void _apply(Offset local, double width, double height) {
    if (width <= 0 || height <= 0) return;
    final saturation = (local.dx / width).clamp(0.0, 1.0);
    final value = (1 - (local.dy / height)).clamp(0.0, 1.0);
    onChanged(saturation, value);
  }

  @override
  Widget build(BuildContext context) {
    final hue = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (!width.isFinite || !height.isFinite || width < 24 || height < 24) {
          return const SizedBox.shrink();
        }
        final dx = hsv.saturation * width;
        final dy = (1 - hsv.value) * height;
        return GestureDetector(
          onPanDown: (d) => _apply(d.localPosition, width, height),
          onPanUpdate: (d) => _apply(d.localPosition, width, height),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [Colors.white, hue]),
                  ),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: _thumbOffset(dx, width),
                top: _thumbOffset(dy, height),
                child: IgnorePointer(
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [
                        BoxShadow(color: Colors.black38, blurRadius: 2),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HueSlider extends StatelessWidget {
  const _HueSlider({required this.hue, required this.onChanged});

  final double hue;
  final ValueChanged<double> onChanged;

  static double _hueFromX(double dx, double width) {
    if (width <= 0) return 0;
    return (dx / width).clamp(0.0, 1.0) * 359.999;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          if (!width.isFinite || width < 24) return const SizedBox.shrink();
          final x = (hue / 360) * width;
          return GestureDetector(
            onPanDown: (d) => onChanged(_hueFromX(d.localPosition.dx, width)),
            onPanUpdate: (d) => onChanged(_hueFromX(d.localPosition.dx, width)),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 12,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFF0000),
                        Color(0xFFFFFF00),
                        Color(0xFF00FF00),
                        Color(0xFF00FFFF),
                        Color(0xFF0000FF),
                        Color(0xFFFF00FF),
                        Color(0xFFFF0000),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: _thumbOffset(x, width, thumb: 24),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [
                        BoxShadow(color: Colors.black38, blurRadius: 3),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

double _thumbOffset(double center, double span, {double thumb = 22}) {
  if (!span.isFinite || span <= thumb) return 0;
  final raw = center - thumb / 2;
  final max = span - thumb;
  if (raw <= 0) return 0;
  if (raw >= max) return max;
  return raw;
}

String _hexText(HSVColor hsv) =>
    '#${(hsv.toColor().toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

int? _parseHex(String raw) {
  var text = raw.trim();
  if (text.startsWith('#')) text = text.substring(1);
  if (text.length == 3) {
    text = text.split('').map((c) => '$c$c').join();
  }
  if (text.length != 6) return null;
  final rgb = int.tryParse(text, radix: 16);
  if (rgb == null) return null;
  return 0xFF000000 | rgb;
}
