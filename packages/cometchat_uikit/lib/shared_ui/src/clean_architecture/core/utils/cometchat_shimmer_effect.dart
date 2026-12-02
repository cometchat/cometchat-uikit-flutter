import 'package:flutter/material.dart';
import '../../presentation/theme/colors/cometchat_color_palette.dart';

class CometChatShimmerEffect extends StatefulWidget {
  const CometChatShimmerEffect({
    super.key,
    required this.child,
    this.linearGradient,
    this.colorPalette,
  });

  final Widget child;
  final LinearGradient? linearGradient;
  final CometChatColorPalette? colorPalette;

  @override
  State<CometChatShimmerEffect> createState() => _CometChatShimmerEffectState();
}

class _CometChatShimmerEffectState extends State<CometChatShimmerEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this)
      ..repeat(min: -0.5, max: 1.5, period: const Duration(milliseconds: 1000));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  LinearGradient get _defaultGradient {
    final palette = widget.colorPalette;
    return LinearGradient(
      colors: [
        palette?.neutral200 ?? Colors.transparent,
        palette?.neutral300 ?? Colors.transparent,
        palette?.neutral400 ?? Colors.transparent,
      ],
      stops: const [0.1, 0.3, 0.4],
      // From the start side to the end side, so the sweep runs right to left
      // in RTL (F9, PR 661 review).
      begin: const AlignmentDirectional(-1.0, -0.3),
      end: const AlignmentDirectional(1.0, 0.3),
      tileMode: TileMode.clamp,
    );
  }

  LinearGradient get _computedGradient {
    final baseGradient = widget.linearGradient ?? _defaultGradient;
    return LinearGradient(
      colors: baseGradient.colors,
      stops: baseGradient.stops,
      begin: baseGradient.begin,
      end: baseGradient.end,
      tileMode: baseGradient.tileMode,
      // Mirror the slide only for a gradient that mirrors itself: the
      // default one, built from AlignmentDirectional. A caller's gradient
      // built from Alignment keeps its fixed orientation and slide
      // (PR 661 round 2, F12).
      transform: _SlidingGradientTransform(
        slidePercent: _controller.value,
        mirrored:
            baseGradient.begin is AlignmentDirectional ||
            baseGradient.end is AlignmentDirectional,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A loading skeleton carries no information; without this a screen reader
    // walks a list of empty placeholder boxes while content is still loading.
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, child) {
          return ShaderMask(
            shaderCallback: (bounds) => _computedGradient.createShader(
              bounds,
              textDirection: Directionality.of(context),
            ),
            blendMode: BlendMode.srcATop,
            child: widget.child,
          );
        },
      ),
    );
  }
}

class _SlidingGradientTransform extends GradientTransform {
  final double slidePercent;

  const _SlidingGradientTransform({
    required this.slidePercent,
    this.mirrored = false,
  });

  /// Whether the gradient follows the text direction, so its slide does too.
  final bool mirrored;

  /// Slides towards the end side for a [mirrored] gradient: rightwards in
  /// LTR, leftwards in RTL. Any other gradient slides rightwards.
  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final sign = mirrored && textDirection == TextDirection.rtl ? -1.0 : 1.0;
    return Matrix4.translationValues(
      sign * bounds.width * slidePercent,
      0.0,
      0.0,
    );
  }
}
