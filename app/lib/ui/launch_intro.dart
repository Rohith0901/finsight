import 'package:flutter/material.dart';

class LaunchIntro extends StatelessWidget {
  const LaunchIntro({super.key, required this.onComplete});
  final VoidCallback onComplete;

  static const _mint = Color(0xFF70E6CF);

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: const Color(0xFF061817),
      body: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: reduceMotion ? 250 : 1550),
        onEnd: onComplete,
        builder: (context, progress, _) {
          final frame = reduceMotion ? 1.0 : progress;
          final mark = const Interval(0, 0.5, curve: Curves.easeOutCubic).transform(frame);
          final title = const Interval(0.14, 0.64, curve: Curves.easeOutCubic).transform(frame);
          final sweep = const Interval(0.36, 0.92).transform(frame);
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.08),
                radius: 0.85,
                colors: [
                  Color.lerp(const Color(0xFF091E1D), const Color(0xFF15514A), mark)!,
                  const Color(0xFF061817),
                ],
              ),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: mark,
                    child: Transform.scale(
                      scale: 0.72 + 0.28 * mark,
                      child: Container(
                        width: 88,
                        height: 88,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF143E38),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: _mint.withValues(alpha: 0.48)),
                          boxShadow: [
                            BoxShadow(color: _mint.withValues(alpha: 0.18 * mark), blurRadius: 34),
                          ],
                        ),
                        child: SizedBox(
                          height: 42,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (var i = 0; i < 3; i++)
                                Container(
                                  width: 9,
                                  height: (19 + i * 10) *
                                      Interval(i * 0.12, 0.55, curve: Curves.easeOutCubic).transform(frame),
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  decoration: BoxDecoration(
                                    color: _mint.withValues(alpha: 0.64 + i * 0.18),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Opacity(
                    opacity: title,
                    child: Transform.translate(
                      offset: Offset(0, 18 * (1 - title)),
                      child: ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (bounds) => LinearGradient(
                          begin: Alignment(-2.8 + 5.6 * sweep, -0.4),
                          end: Alignment(-1.2 + 5.6 * sweep, 0.4),
                          colors: const [Color(0xFFEBFFFA), _mint, Color(0xFFEBFFFA)],
                        ).createShader(bounds),
                        child: Text(
                          'FinSight',
                          style: Theme.of(context).textTheme.displayMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.6,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
