import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';
import 'package:production_tracker/widgets/caption.dart';

/// A card with a tappable header (caption + count + chevron) that shows or
/// hides its content. The parent can keep the state (via [expanded] +
/// [onChanged]) so it survives rebuilds, e.g. while searching.
class CollapsibleCard extends StatefulWidget {
  const CollapsibleCard({
    super.key,
    required this.title,
    required this.children,
    this.count,
    this.expanded = false,
    this.onChanged,
    this.plain = false,
  });

  final String title;
  final int? count;
  final List<Widget> children;
  final bool expanded;
  final ValueChanged<bool>? onChanged;

  /// Plain: no card around it (for sections whose children are cards themselves).
  final bool plain;

  @override
  State<CollapsibleCard> createState() => _CollapsibleCardState();
}

class _CollapsibleCardState extends State<CollapsibleCard> with SingleTickerProviderStateMixin {
  late bool _expanded = widget.expanded;

  // Opens and closes smoothly, but quickly: a short grow + fade.
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    reverseDuration: const Duration(milliseconds: 200),
    value: _expanded ? 1 : 0,
  );
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void dispose() {
    _curve.dispose();
    _animation.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    _expanded ? _animation.forward() : _animation.reverse();
    widget.onChanged?.call(_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final header = Semantics(
      button: true,
      expanded: _expanded,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _toggle,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: widget.plain ? 12 : 4),
          child: Row(
            children: [
              Expanded(child: Caption(widget.title)),
              if (widget.count != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.neutralSoft, borderRadius: BorderRadius.circular(10)),
                  child: Text('${widget.count}', style: AppText.small.copyWith(color: AppColors.dark, fontWeight: FontWeight.w700)),
                ),
              const SizedBox(width: 4),
              // The chevron turns over as the section opens.
              AnimatedRotation(
                turns: _expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                child: const Icon(Icons.expand_more, color: AppColors.dark),
              ),
            ],
          ),
        ),
      ),
    );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: widget.plain ? 4 : 8),
        ...widget.children,
      ],
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        AnimatedBuilder(
          animation: _curve,
          child: body,
          builder: (context, child) {
            final t = _curve.value;
            if (t == 0) return const SizedBox.shrink(); // closed: content not built at all
            // Grows from the top. Clipped only WHILE moving: once open, the
            // cards' soft shadows must show in full.
            return ClipRect(
              clipBehavior: t < 1 ? Clip.hardEdge : Clip.none,
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: t,
                child: Opacity(opacity: t, child: child),
              ),
            );
          },
        ),
      ],
    );

    return widget.plain ? content : AppCard(padding: const EdgeInsets.fromLTRB(20, 14, 20, 14), child: content);
  }
}
