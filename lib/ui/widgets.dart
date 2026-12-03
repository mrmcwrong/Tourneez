import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:tourneez/data/backup.dart';
import 'package:tourneez/data/logo_storage.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/ui/theme.dart';

/// App-level messenger so toasts from sheets/dialogs appear immediately.
final tourneezMessengerKey = GlobalKey<ScaffoldMessengerState>();

void showAppSnackBar(String message) {
  final messenger = tourneezMessengerKey.currentState;
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 2200),
      ),
    );
}

// ---------------------------------------------------------------------------
// Surfaces
// ---------------------------------------------------------------------------

/// Standard raised surface: soft layered shadow, hairline edge, and — when
/// tappable — a slight scale dip so taps feel physical.
class TourneezCard extends StatelessWidget {
  const TourneezCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(TourneezTokens.space4),
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.radius = TourneezTokens.radiusLg,
    this.lifted = false,
    this.accent,
    this.clip = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final bool lifted;

  /// Draws a colour bar down the leading edge — used to tie a card to a team
  /// kit or a status.
  final Color? accent;

  final bool clip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = TourneezTokens.of(context);
    final shape = BorderRadius.circular(radius);
    final surface = color ?? theme.cardTheme.color ?? theme.colorScheme.surface;

    Widget content = Padding(padding: padding, child: child);

    if (accent != null) {
      content = Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 4,
            child: ColoredBox(color: accent!),
          ),
          content,
        ],
      );
    }

    // Material sits inside the painted card so ListTile ink is not covered by
    // the DecoratedBox background (Flutter asserts when that happens).
    Widget body = DecoratedBox(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: shape,
        border: Border.all(color: borderColor ?? tokens.hairline),
        boxShadow: lifted ? tokens.liftedShadow : tokens.cardShadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: shape,
        clipBehavior: clip ? Clip.antiAlias : Clip.none,
        child: content,
      ),
    );

    if (onTap != null || onLongPress != null) {
      body = Pressable(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: shape,
        child: body,
      );
    }

    return Padding(padding: margin, child: body);
  }
}

/// Tap target that dips slightly while held. Ink stays on top so Material's
/// ripple still reads.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius,
    this.scale = 0.978,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final radius =
        widget.borderRadius ?? BorderRadius.circular(TourneezTokens.radiusLg);

    return AnimatedScale(
      scale: enabled && _down ? widget.scale : 1,
      duration: TourneezTokens.durationFast,
      curve: TourneezTokens.curveStandard,
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onTap,
                onLongPress: widget.onLongPress,
                borderRadius: radius,
                onTapDown: enabled ? (_) => _set(true) : null,
                onTapUp: enabled ? (_) => _set(false) : null,
                onTapCancel: enabled ? () => _set(false) : null,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fades and lifts content into place. Used to stagger list and section
/// entrances so screens assemble rather than snap.
class EntranceFade extends StatefulWidget {
  const EntranceFade({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 14,
  });

  final Widget child;

  /// Position in a list; later items start slightly later.
  final int index;
  final double offset;

  @override
  State<EntranceFade> createState() => _EntranceFadeState();
}

class _EntranceFadeState extends State<EntranceFade>
    with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;
  Animation<double>? _curve;

  /// Once the entrance has played, the animated wrappers are torn down so the
  /// row is a plain subtree again. Long lists would otherwise each keep a
  /// ticker and an opacity layer alive for the life of the screen.
  bool _done = false;

  @override
  void initState() {
    super.initState();
    final ctrl = AnimationController(
      vsync: this,
      duration: TourneezTokens.durationSlow,
    );
    _ctrl = ctrl;
    _curve = CurvedAnimation(
      parent: ctrl,
      curve: TourneezTokens.curveEmphasized,
    );
    ctrl.addStatusListener((status) {
      if (status != AnimationStatus.completed || !mounted) return;
      ctrl.dispose();
      _ctrl = null;
      _curve = null;
      setState(() => _done = true);
    });

    // Cap the cascade so a long list never leaves the tail blank.
    final delay = math.min(widget.index, 8) * 45;
    if (delay == 0) {
      ctrl.forward();
    } else {
      Future<void>.delayed(Duration(milliseconds: delay), () {
        if (mounted) _ctrl?.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    return FadeTransition(
      opacity: _curve!,
      child: AnimatedBuilder(
        animation: _curve!,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, widget.offset * (1 - _curve!.value)),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Faint diagonal stripe wash. Gives hero areas a pitch-like texture without
/// reading as noise.
class PitchBackdrop extends StatelessWidget {
  const PitchBackdrop({super.key, required this.child, this.opacity = 1});

  final Widget child;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final tokens = TourneezTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: tokens.heroGradient,
        ),
      ),
      child: CustomPaint(
        painter: _StripePainter(
          color: Theme.of(
            context,
          ).colorScheme.primary.withValues(alpha: 0.035 * opacity),
        ),
        // The stripes never change; keep them off the parent's repaint path.
        isComplex: true,
        willChange: false,
        child: child,
      ),
    );
  }
}

class _StripePainter extends CustomPainter {
  const _StripePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 14;
    const gap = 44.0;
    for (var x = -size.height; x < size.width + size.height; x += gap) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_StripePainter old) => old.color != color;
}

// ---------------------------------------------------------------------------
// Identity
// ---------------------------------------------------------------------------

/// The Tourneez wordmark: serif type with the trailing letters carrying the
/// brand gradient.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.fontSize = 26});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          'Tournee',
          style: TourneezText.brand.copyWith(
            fontSize: fontSize,
            color: scheme.onSurface,
          ),
        ),
        Text(
          'z',
          style: TourneezText.brand.copyWith(
            fontSize: fontSize,
            color: scheme.primary,
          ),
        ),
        Padding(
          padding: EdgeInsets.only(left: fontSize * 0.09, bottom: 2),
          child: Container(
            width: fontSize * 0.17,
            height: fontSize * 0.17,
            decoration: BoxDecoration(
              color: scheme.secondary,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }
}

class TeamLogo extends StatelessWidget {
  const TeamLogo({
    super.key,
    this.path,
    this.name,
    this.colorArgb,
    this.size = 40,
  });

  final String? path;
  final String? name;
  final int? colorArgb;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Theme.of(context).colorScheme.primary;
    final color = colorArgb != null ? Color(colorArgb!) : fallback;
    final initial = (name?.isNotEmpty == true)
        ? name!.characters.first.toUpperCase()
        : '?';

    // Decode near display resolution, snapped to a few buckets so logos drawn
    // at slightly different sizes reuse one decoded bitmap instead of forcing
    // a fresh decode per size.
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final cacheSize = _logoDecodeBucket(size * dpr);

    final bytes = decodeDataUrl(path);
    final Widget child;
    if (bytes != null) {
      child = Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        cacheWidth: cacheSize,
        cacheHeight: cacheSize,
        filterQuality: FilterQuality.low,
        errorBuilder: (context, error, stackTrace) =>
            _Initial(initial: initial, size: size, color: color),
      );
    } else if (isAssetLogoPath(path)) {
      child = Image.asset(
        path!,
        width: size,
        height: size,
        fit: BoxFit.contain,
        cacheWidth: cacheSize,
        cacheHeight: cacheSize,
        filterQuality: FilterQuality.low,
        errorBuilder: (context, error, stackTrace) =>
            _Initial(initial: initial, size: size, color: color),
      );
    } else {
      child = _Initial(initial: initial, size: size, color: color);
    }

    return SizedBox(width: size, height: size, child: child);
  }
}

int _logoDecodeBucket(double target) {
  if (target <= 64) return 64;
  if (target <= 128) return 128;
  if (target <= 192) return 192;
  return 256;
}

/// Soft row tint from a team's kit color.
Color teamRowTint(int colorArgb, {double alpha = 0.16}) =>
    Color(colorArgb).withValues(alpha: alpha);

class _Initial extends StatelessWidget {
  const _Initial({required this.initial, required this.size, this.color});

  final String initial;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.withValues(alpha: 0.22), c.withValues(alpha: 0.10)],
        ),
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(color: c.withValues(alpha: 0.42), width: 1.4),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: size * 0.42,
          color: c,
          height: 1,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Status and stats
// ---------------------------------------------------------------------------

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.onTap});

  final TournamentStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = TourneezTokens.of(context);
    final (label, color) = switch (status) {
      TournamentStatus.draft => (
        'Draft',
        scheme.onSurface.withValues(alpha: 0.5),
      ),
      TournamentStatus.active => ('Active', tokens.success),
      TournamentStatus.completed => ('Completed', scheme.secondary),
    };
    return _NamedStatusChip(
      label: label,
      color: color,
      onTap: onTap,
      pulse: status == TournamentStatus.active,
    );
  }
}

class LeagueStatusChip extends StatelessWidget {
  const LeagueStatusChip({super.key, required this.status, this.onTap});

  final LeagueStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = TourneezTokens.of(context);
    final (label, color) = switch (status) {
      LeagueStatus.draft => ('Draft', scheme.onSurface.withValues(alpha: 0.5)),
      LeagueStatus.active => ('In season', tokens.success),
      LeagueStatus.completed => ('Completed', scheme.secondary),
    };
    return _NamedStatusChip(
      label: label,
      color: color,
      onTap: onTap,
      pulse: status == LeagueStatus.active,
    );
  }
}

class _NamedStatusChip extends StatelessWidget {
  const _NamedStatusChip({
    required this.label,
    required this.color,
    this.onTap,
    this.pulse = false,
  });

  final String label;
  final Color color;
  final VoidCallback? onTap;

  /// Live events get a filled dot with a halo so they stand out in a list.
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(TourneezTokens.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.26)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: pulse
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.5),
                        blurRadius: 5,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TourneezText.eyebrow.copyWith(color: color, fontSize: 10.5),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(TourneezTokens.radiusPill),
      child: chip,
    );
  }
}

class PowerBadge extends StatelessWidget {
  const PowerBadge({super.key, required this.power});

  final int power;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hot = power >= 60;
    final color = hot ? scheme.secondary : scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(TourneezTokens.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hot ? Icons.local_fire_department : Icons.bolt,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 3),
          Text(
            '$power',
            style: TourneezText.stat.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Rank indicator for standings and brackets. The podium gets metal colours;
/// everything else is a quiet numeral.
class RankMedal extends StatelessWidget {
  const RankMedal({super.key, required this.rank, this.size = 24});

  final int rank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = TourneezTokens.of(context);
    final medal = switch (rank) {
      1 => tokens.gold,
      2 => const Color(0xFF9AA5A0),
      3 => const Color(0xFFB07A4B),
      _ => null,
    };

    if (medal == null) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Text(
            '$rank',
            style: TourneezText.stat.copyWith(
              fontSize: size * 0.54,
              color: scheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: medal.withValues(alpha: 0.18),
        border: Border.all(color: medal.withValues(alpha: 0.6), width: 1.4),
      ),
      alignment: Alignment.center,
      child: Text(
        '$rank',
        style: TourneezText.stat.copyWith(
          fontSize: size * 0.5,
          fontWeight: FontWeight.w800,
          color: medal,
        ),
      ),
    );
  }
}

/// Centre pill on a match card. Keeps scores on tabular digits so a column of
/// results stays aligned.
class ScorePill extends StatelessWidget {
  const ScorePill({
    super.key,
    required this.text,
    this.subtitle,
    this.emphasis = false,
    this.fontSize = 18,
  });

  final String text;
  final String? subtitle;

  /// Played matches read louder than fixtures.
  final bool emphasis;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = TourneezTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: emphasis
            ? scheme.primary.withValues(alpha: 0.10)
            : scheme.surfaceContainerLowest.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
        border: Border.all(
          color: emphasis
              ? scheme.primary.withValues(alpha: 0.28)
              : tokens.hairline,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: TourneezText.score.copyWith(
              fontSize: fontSize,
              color: emphasis ? scheme.primary : scheme.onSurface,
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Structure
// ---------------------------------------------------------------------------

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.subtitle,
    this.count,
  });

  final String title;
  final Widget? trailing;
  final String? subtitle;

  /// Shown as a quiet pill beside the title, e.g. the number of tournaments.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 3,
            height: 18,
            margin: const EdgeInsets.only(right: 10),
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: TourneezText.section.copyWith(
                          color: scheme.onSurface,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (count != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(
                            TourneezTokens.radiusPill,
                          ),
                        ),
                        child: Text(
                          '$count',
                          style: TourneezText.stat.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface.withValues(alpha: 0.58),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Small all-caps label for grouping content inside a card.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TourneezText.eyebrow.copyWith(
        color:
            color ??
            Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message = '',
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.primary.withValues(alpha: 0.16),
                  scheme.secondary.withValues(alpha: 0.10),
                ],
              ),
            ),
            alignment: Alignment.center,
            child: Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surface,
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.16),
                ),
              ),
              child: Icon(icon, size: 30, color: scheme.primary),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            title,
            style: TourneezText.heading.copyWith(color: scheme.onSurface),
            textAlign: TextAlign.center,
          ),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.6),
                height: 1.5,
              ),
              textAlign: TextAlign.center,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (action != null) ...[const SizedBox(height: 24), action!],
        ],
      ),
    );

    return Center(
      child: SingleChildScrollView(child: EntranceFade(child: content)),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading
// ---------------------------------------------------------------------------

/// A single shimmering placeholder block.
class Skeleton extends StatefulWidget {
  const Skeleton({
    super.key,
    this.width,
    this.height = 16,
    this.radius = TourneezTokens.radiusSm,
    this.shape = BoxShape.rectangle,
  });

  final double? width;
  final double height;
  final double radius;
  final BoxShape shape;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

/// One clock drives every shimmer on screen. A loading list contains dozens of
/// [Skeleton]s, and giving each its own repeating ticker is pure overhead —
/// they all animate in lockstep anyway.
class _ShimmerClock extends ChangeNotifier {
  static final _ShimmerClock instance = _ShimmerClock._();

  _ShimmerClock._();

  static const _period = 1250;

  Ticker? _ticker;
  int _listeners = 0;
  double value = 0;

  void attach(VoidCallback listener) {
    addListener(listener);
    if (_listeners++ == 0) {
      _ticker = Ticker((elapsed) {
        value = (elapsed.inMilliseconds % _period) / _period;
        notifyListeners();
      })..start();
    }
  }

  void detach(VoidCallback listener) {
    removeListener(listener);
    if (--_listeners == 0) {
      _ticker?.dispose();
      _ticker = null;
    }
  }
}

class _SkeletonState extends State<Skeleton> {
  void _tick() => setState(() {});

  @override
  void initState() {
    super.initState();
    _ShimmerClock.instance.attach(_tick);
  }

  @override
  void dispose() {
    _ShimmerClock.instance.detach(_tick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.onSurface.withValues(alpha: 0.06);
    final highlight = scheme.onSurface.withValues(alpha: 0.11);

    final t = _ShimmerClock.instance.value;
    // Keep placeholders out of the accessibility tree. On Windows their
    // continuous rebuilds otherwise spam AXTree update failures.
    return ExcludeSemantics(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: widget.shape,
            borderRadius: widget.shape == BoxShape.rectangle
                ? BorderRadius.circular(widget.radius)
                : null,
            gradient: LinearGradient(
              begin: Alignment(-1 - 2 * (1 - t), 0),
              end: Alignment(1 - 2 * (1 - t), 0),
              colors: [base, highlight, base],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder stack shown while a list loads, so navigation lands on layout
/// rather than a spinner on an empty screen.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.itemCount = 5,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 16),
    this.itemHeight = 76,
  });

  final int itemCount;
  final EdgeInsets padding;
  final double itemHeight;

  @override
  Widget build(BuildContext context) {
    final tokens = TourneezTokens.of(context);
    // A Column (not ListView) so this works inside SliverToBoxAdapter and
    // other parents that leave height unbounded.
    return IgnorePointer(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var index = 0; index < itemCount; index++) ...[
              if (index > 0) const SizedBox(height: 10),
              Opacity(
                // Fade the tail so the list reads as continuing past the fold.
                opacity: 1 - (index / (itemCount + 2)),
                child: Container(
                  height: itemHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(
                      TourneezTokens.radiusLg,
                    ),
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: const Row(
                    children: [
                      Skeleton(width: 40, height: 40, shape: BoxShape.circle),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Skeleton(width: 150, height: 13),
                            SizedBox(height: 8),
                            Skeleton(width: 90, height: 11),
                          ],
                        ),
                      ),
                      Skeleton(width: 58, height: 22, radius: 999),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Branded spinner for the handful of places a skeleton does not fit.
class AppLoader extends StatelessWidget {
  const AppLoader({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              strokeWidth: 2.6,
              strokeCap: StrokeCap.round,
              color: scheme.primary,
            ),
          ),
          if (label != null) ...[
            const SizedBox(height: 14),
            Text(
              label!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Short user-facing error text (avoids dumping huge stack traces into the UI).
String friendlyErrorMessage(Object error) {
  if (error is BackupException) return error.message;
  final raw = error.toString();
  if (raw.startsWith('FormatException:')) {
    return raw.replaceFirst('FormatException: ', '');
  }
  if (raw.contains('Logo file is too large')) {
    return 'That logo file is too large. Pick an image under 8 MB.';
  }
  if (raw.contains('dart:io') || raw.contains('Unsupported operation')) {
    return 'This action is not available in the current browser session. '
        'Try again, or run the Windows/desktop app if it keeps failing.';
  }
  if (raw.contains('web` parameter') || raw.contains('sqlite3.wasm')) {
    return 'Local database is not ready for web yet. Restart after updating.';
  }
  final firstLine = raw.split('\n').first.trim();
  if (firstLine.length > 160) {
    return '${firstLine.substring(0, 157)}...';
  }
  return firstLine.isEmpty ? 'Something went wrong.' : firstLine;
}

/// Pads dialogs/sheets above the on-screen keyboard.
Widget keyboardAware({required BuildContext context, required Widget child}) {
  final bottom = MediaQuery.viewInsetsOf(context).bottom;
  return Padding(
    padding: EdgeInsets.only(bottom: bottom),
    child: child,
  );
}
