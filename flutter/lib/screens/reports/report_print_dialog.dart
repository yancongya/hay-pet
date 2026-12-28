import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/pet.dart';
import '../../providers/media_access_provider.dart';
import '../../services/media_access_service.dart';
import '../../utils/export_downloader.dart';
import '../../theme/tokens.dart';
import '../../theme/appearance.dart';
import '../../utils/insights_metrics.dart';
import '../../utils/report_summaries.dart';
import '../../widgets/common/media_image.dart';

enum FlutterReportKind { annual, weight, expense, event }

String _annualTitleFor(InsightMetrics metrics) {
  if (metrics.expense.categoryRanking.isNotEmpty) {
    return '${metrics.expense.categoryRanking.first.label}补给官';
  }
  if (metrics.event.typeRanking.isNotEmpty) {
    return '${metrics.event.typeRanking.first.label}记录员';
  }
  if (metrics.weight.hasData) return '健康观察员';
  return '成长记录员';
}

class ReportPrintDialog extends ConsumerStatefulWidget {
  const ReportPrintDialog({
    super.key,
    required this.kind,
    required this.pet,
    required this.metrics,
    required this.year,
    this.annualTitle,
    this.annualPhotoCount = 0,
  });

  final FlutterReportKind kind;
  final Pet pet;
  final InsightMetrics metrics;
  final int year;
  final String? annualTitle;
  final int annualPhotoCount;

  static Future<void> show(
    BuildContext context, {
    required FlutterReportKind kind,
    required Pet pet,
    required InsightMetrics metrics,
    required int year,
    String? annualTitle,
    int annualPhotoCount = 0,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.68),
      builder: (_) => ReportPrintDialog(
        kind: kind,
        pet: pet,
        metrics: metrics,
        year: year,
        annualTitle: annualTitle,
        annualPhotoCount: annualPhotoCount,
      ),
    );
  }

  @override
  ConsumerState<ReportPrintDialog> createState() => _ReportPrintDialogState();
}

class _ReportPrintDialogState extends ConsumerState<ReportPrintDialog>
    with SingleTickerProviderStateMixin {
  final _posterKey = GlobalKey();
  late final AnimationController _controller;
  late final Animation<double> _printerSlide;
  late final Animation<double> _paperExtent;
  late final Animation<double> _contentOpacity;
  late final Animation<double> _actionsOpacity;
  bool _saving = false;
  double _dragOffset = 0;
  late final MediaAccessService _media;

  @override
  void initState() {
    super.initState();
    _media = ref.read(mediaAccessProvider);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
      // The app's local motion choice is authoritative. Explicit slide must
      // not be silently shortened by the platform's accessibility factor.
      animationBehavior: AnimationBehavior.preserve,
    );
    _printerSlide = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.22, curve: Curves.easeOutBack),
    );
    _paperExtent = CurvedAnimation(
      parent: _controller,
      curve: const Interval(
        0.18,
        0.88,
        curve: Cubic(0.72, 0, 0.28, 1),
      ),
    );
    _contentOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.32, 0.72, curve: Curves.easeOut),
    );
    _actionsOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.88, 1, curve: Curves.easeOut),
    );
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!HayPetAppearance.tabMotionEnabled(context)) {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _savePoster() async {
    if (_saving || !_media.isCurrentSession) return;
    final boundary =
        _posterKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    setState(() => _saving = true);
    try {
      final image = await boundary.toImage(pixelRatio: 3);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (!mounted || !_media.isCurrentSession) return;
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();
      final fileName =
          'haypet-${widget.kind.name}-${widget.year}-${widget.pet.name}.png';
      final savedPath = await saveExportBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: 'image/png',
      );
      if (!mounted || !_media.isCurrentSession) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已生成图片：$savedPath')),
      );
    } catch (_) {
      if (!mounted || !_media.isCurrentSession) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('生成图片失败，请重试')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  double _posterHeight() {
    final expenseRows = widget.metrics.expense.categoryRanking.take(7).length;
    final eventRows = widget.metrics.event.typeRanking.take(6).length;
    final hiddenEventRows =
        math.max(0, widget.metrics.event.typeRanking.length - eventRows);
    return switch (widget.kind) {
      FlutterReportKind.annual => 680.0,
      FlutterReportKind.weight => 820.0,
      FlutterReportKind.expense => 550.0 + expenseRows * 28.0,
      FlutterReportKind.event =>
        760.0 + eventRows * 34.0 + hiddenEventRows * 20.0,
    };
  }

  Future<void> _dismissPrinted() async {
    if (HayPetAppearance.tabMotionEnabled(context)) {
      await _controller.reverse();
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final currentMedia = ref.watch(mediaAccessProvider);
    if (!identical(currentMedia, _media) || !_media.isCurrentSession) {
      return AlertDialog(
        content: const Text('账号状态已变更，请重新打开报告'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('关闭'))
        ],
      );
    }
    final posterHeight = _posterHeight();
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        child: LayoutBuilder(builder: (context, constraints) {
          final screenHeight = constraints.maxHeight;
          // The exported artwork always stays at 372 logical pixels wide.
          // Only its preview scales to the actual parent constraints.
          final paperWidth =
              math.min(372.0, math.max(1.0, constraints.maxWidth - 24));
          final paperScale = paperWidth / 372;
          return AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final printerY = -86 + (_printerSlide.value * 44);
              final maxPaper = posterHeight * paperScale;
              final visiblePaper =
                  math.max(43.0 * paperScale, maxPaper * _paperExtent.value);
              final jitter = math.sin(_controller.value * math.pi * 34) * 0.45;
              final isPrinted = _paperExtent.value > 0.995;
              return Stack(
                children: [
                  Positioned.fill(
                    top: 42,
                    child: GestureDetector(
                      onVerticalDragUpdate: isPrinted
                          ? (details) {
                              setState(() {
                                _dragOffset = (_dragOffset + details.delta.dy)
                                    .clamp(
                                      -screenHeight * 0.42,
                                      80.0,
                                    )
                                    .toDouble();
                              });
                            }
                          : null,
                      onVerticalDragEnd: isPrinted
                          ? (_) {
                              if (_dragOffset < -screenHeight / 3) {
                                _dismissPrinted();
                                return;
                              }
                              setState(() => _dragOffset = 0);
                            }
                          : null,
                      child: SingleChildScrollView(
                        physics: isPrinted
                            ? const BouncingScrollPhysics()
                            : const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                            0,
                            0,
                            0,
                            math.max(
                                144,
                                144 +
                                    (MediaQuery.textScalerOf(context)
                                                .scale(14) -
                                            14) *
                                        4)),
                        child: Column(
                          children: [
                            Transform.translate(
                              offset: Offset(0, _dragOffset),
                              child: ClipRect(
                                child: SizedBox(
                                  key: const ValueKey('report-visible-paper'),
                                  height: isPrinted ? maxPaper : visiblePaper,
                                  width: paperWidth,
                                  child: OverflowBox(
                                    alignment: Alignment.topCenter,
                                    minWidth: paperWidth,
                                    maxWidth: paperWidth,
                                    minHeight: maxPaper,
                                    maxHeight: maxPaper,
                                    child: FittedBox(
                                      fit: BoxFit.contain,
                                      alignment: Alignment.topCenter,
                                      child: Opacity(
                                        opacity: _contentOpacity.value,
                                        child: Transform.translate(
                                          offset: Offset(jitter, 0),
                                          child: RepaintBoundary(
                                            key: _posterKey,
                                            child: MediaQuery(
                                              data: MediaQuery.of(context)
                                                  .copyWith(
                                                      textScaler:
                                                          TextScaler.noScaling),
                                              child: SizedBox(
                                                key: const ValueKey(
                                                    'report-export-artwork'),
                                                width: 372,
                                                height: posterHeight,
                                                child: _PosterForKind(
                                                  kind: widget.kind,
                                                  pet: widget.pet,
                                                  metrics: widget.metrics,
                                                  year: widget.year,
                                                  annualTitle:
                                                      widget.annualTitle,
                                                  annualPhotoCount:
                                                      widget.annualPhotoCount,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 10,
                    child: IgnorePointer(
                      ignoring: !isPrinted || _actionsOpacity.value < 0.99,
                      child: FadeTransition(
                        opacity: _actionsOpacity,
                        child: _ReportActions(
                          saving: _saving,
                          onSave: _savePoster,
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: IgnorePointer(
                      child: Transform.translate(
                        offset: Offset(0, printerY),
                        child: const _PrinterHead(),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 45,
                    right: 10,
                    child: IconButton.filledTonal(
                      tooltip: '关闭报告预览',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ],
              );
            },
          );
        }),
      ),
    );
  }
}

class _PrinterHead extends StatelessWidget {
  const _PrinterHead();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 404,
      height: 86,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: Colors.black.withValues(alpha: 0.22), width: 2),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFD8D8D8)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 46,
            right: 58,
            bottom: 18,
            child: Container(
              height: 13,
              decoration: BoxDecoration(
                color: const Color(0xFF101010),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 4,
                    offset: Offset(0, -1),
                  ),
                ],
              ),
            ),
          ),
          const Positioned(
            right: 24,
            bottom: 15,
            child: _PulseDot(color: Color(0xFF8ED7AD)),
          ),
        ],
      ),
    );
  }
}

class _ReportActions extends StatelessWidget {
  const _ReportActions({
    required this.saving,
    required this.onSave,
  });

  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Card(
        margin: EdgeInsets.zero,
        child: Padding(
            padding: const EdgeInsets.all(HayPetSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: saving ? null : onSave,
                    icon: const Icon(Icons.download_outlined),
                    label: Text(saving ? '生成中...' : '下载图片'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('分享链接已准备好')),
                      );
                    },
                    icon: const Icon(Icons.ios_share_outlined),
                    label: const Text('系统分享'),
                  ),
                ),
              ],
            )));
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
      lowerBound: 0.52,
      upperBound: 1,
    )..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.65),
              blurRadius: 18,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }
}

class _PosterForKind extends StatelessWidget {
  const _PosterForKind({
    required this.kind,
    required this.pet,
    required this.metrics,
    required this.year,
    required this.annualTitle,
    required this.annualPhotoCount,
  });

  final FlutterReportKind kind;
  final Pet pet;
  final InsightMetrics metrics;
  final int year;
  final String? annualTitle;
  final int annualPhotoCount;

  @override
  Widget build(BuildContext context) {
    return switch (kind) {
      FlutterReportKind.annual => _AnnualPoster(
          pet: pet,
          metrics: metrics,
          year: year,
          title: annualTitle ?? _annualTitleFor(metrics),
          photoCount: annualPhotoCount,
        ),
      FlutterReportKind.weight => _WeightPoster(pet: pet, metrics: metrics),
      FlutterReportKind.expense => _ExpensePoster(pet: pet, metrics: metrics),
      FlutterReportKind.event => _EventPoster(pet: pet, metrics: metrics),
    };
  }
}

class _PosterBase extends StatelessWidget {
  const _PosterBase({
    required this.child,
    this.background = const Color(0xFFF7F4EF),
    this.radius = 18,
    this.border = true,
  });

  final Widget child;
  final Color background;
  final double radius;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(radius),
        border: border
            ? Border.all(color: const Color(0xFF171717), width: 2)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            offset: const Offset(8, 9),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: _GridPaperPainter(),
          child: child,
        ),
      ),
    );
  }
}

class _GridPaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x1A171717)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += 18) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y <= size.height; y += 18) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PetAvatar extends StatelessWidget {
  const _PetAvatar({required this.pet, this.size = 54});

  final Pet pet;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initial = pet.name.isEmpty ? '宠' : pet.name.characters.first;
    final avatarUrl = pet.avatarUrl?.trim();
    final hasNetworkAvatar = avatarUrl != null &&
        avatarUrl.isNotEmpty &&
        !avatarUrl.startsWith('mock://');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E8),
        borderRadius: BorderRadius.circular(size / 3),
        border: Border.all(color: const Color(0xFF171717), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            offset: const Offset(4, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 3 - 2),
        child: !hasNetworkAvatar
            ? Center(
                child: avatarUrl?.startsWith('mock://') ?? false
                    ? Icon(
                        pet.type == 'cat'
                            ? Icons.cruelty_free
                            : Icons.flutter_dash,
                        size: size * 0.52,
                        color: const Color(0xFF171717),
                      )
                    : Text(
                        initial,
                        style: TextStyle(
                          fontSize: size * 0.36,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF171717),
                        ),
                      ),
              )
            : MediaImage(
                avatarUrl,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontSize: size * 0.36,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF171717),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _AnnualPoster extends StatelessWidget {
  const _AnnualPoster({
    required this.pet,
    required this.metrics,
    required this.year,
    required this.title,
    required this.photoCount,
  });

  final Pet pet;
  final InsightMetrics metrics;
  final int year;
  final String title;
  final int photoCount;

  @override
  Widget build(BuildContext context) {
    final stats = [
      ('成长片段', '${metrics.totalRecords}'),
      ('记录天数', '${metrics.activeDays}'),
      ('生活事件', '${metrics.event.records.length}'),
      ('照片回忆', '$photoCount'),
    ];
    return _PosterBase(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: _ScaleDownContent(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('HeyPet', style: _smallMono),
                  Text('$year 年度小传', style: _smallBold),
                ],
              ),
              const SizedBox(height: 28),
              Center(
                child: Column(
                  children: [
                    _PetAvatar(pet: pet, size: 104),
                    const SizedBox(height: 14),
                    Text(pet.name, style: _captionBold),
                    const SizedBox(height: 8),
                    Text(title, style: _posterTitle),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _TwoColumnGrid(
                itemHeight: 92,
                children: [
                  for (final item in stats)
                    _SketchBox(value: item.$2, label: item.$1),
                ],
              ),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: _sketchDecoration(),
                child: const Text(
                  '这一年，普通日子被一笔一划保存了下来。',
                  style: _bodyBold,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('宠物成长记录', style: _smallMuted),
                      SizedBox(height: 4),
                      Text('HeyPet 年度小传', style: _smallBold),
                    ],
                  ),
                  _ReportQr(
                    data: 'haypet://annual/${pet.id}?year=$year',
                    size: 68,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeightPoster extends StatelessWidget {
  const _WeightPoster({required this.pet, required this.metrics});

  final Pet pet;
  final InsightMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final summary = buildWeightReportSummary(metrics);
    final weight = metrics.weight;
    final delta = weight.change;
    return _PosterBase(
      background: const Color(0xFFF4FFFA),
      border: false,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PetAvatar(pet: pet, size: 58),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _LabelPill(
                        text: '健康报告',
                        color: Color(0xFF8ED7AD),
                      ),
                      const SizedBox(height: 7),
                      Text('${pet.name} 体重观察', style: _sectionTitle),
                      const SizedBox(height: 3),
                      Text(summary.headline, style: _smallMutedBold),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: _softBox(Colors.white.withValues(alpha: 0.86)),
              child: Row(
                children: [
                  Expanded(
                    child: _ReportBigNumber(
                      label: '最新',
                      value: summary.latestText,
                      footnote: '变化 ${summary.changeText}',
                    ),
                  ),
                  const SizedBox(width: 12),
                  _StatusStamp(text: summary.status),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _softBox(const Color(0xFFFFFFFF)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('观察曲线', style: _bodyBold),
                      _LabelPill(
                        text: metrics.period.label,
                        color: const Color(0xFFDDF2E8),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 128,
                    child: CustomPaint(
                      painter: _LineChartPainter(summary.trend),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child:
                            _MiniStat(label: '样本', value: summary.sampleText),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child:
                            _MiniStat(label: '均值', value: summary.averageText),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniStat(label: '区间', value: summary.rangeText),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: _softBox(const Color(0xFFE9F6F0)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.health_and_safety_outlined,
                      size: 22, color: Color(0xFF109B73)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(summary.analysis, style: _smallBold)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _HealthGauge(
              value: weight.records.isEmpty
                  ? 0.5
                  : (delta + 2.0).clamp(0.0, 4.0) / 4.0,
              label: delta.abs() < 0.6 ? '波动较小' : '需要继续观察',
            ),
            const Spacer(),
            _PosterQrFooter(
              text: '扫码查看体重明细',
              data:
                  'haypet://insights/weight/${pet.id}?period=${metrics.period.label}',
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpensePoster extends StatelessWidget {
  const _ExpensePoster({required this.pet, required this.metrics});

  final Pet pet;
  final InsightMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final summary = buildExpenseReportSummary(metrics);
    final total = metrics.expense.total;
    return _PosterBase(
      background: const Color(0xFFFBFAF4),
      radius: 4,
      border: false,
      child: CustomPaint(
        painter: _ReceiptPaperPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PetAvatar(pet: pet, size: 50),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('HeyPet CARE RECEIPT', style: _receiptSmall),
                        const SizedBox(height: 2),
                        const Text('照顾花费收据', style: _sectionTitle),
                        Text('${pet.name} / ${metrics.period.label}',
                            style: _smallMuted),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('NO.', style: _tinyMuted),
                      Text(summary.receiptNo, style: _smallBold),
                    ],
                  ),
                ],
              ),
              const Divider(height: 18, thickness: 2, color: Color(0xFF171717)),
              Text(summary.headline, style: _bodyBold),
              const SizedBox(height: 4),
              Text(summary.analysis, style: _smallMutedBold),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ReceiptSummaryCell(
                      label: '日均',
                      value: summary.dailyAverageText,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ReceiptSummaryCell(
                      label: '笔均',
                      value: summary.transactionAverageText,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ReceiptSummaryCell(
                      label: summary.topCategory,
                      value: summary.topCategoryPercent,
                    ),
                  ),
                ],
              ),
              const Divider(height: 18, thickness: 2, color: Color(0xFF171717)),
              const Row(
                children: [
                  Expanded(child: Text('项目', style: _smallBold)),
                  SizedBox(width: 48, child: Text('笔数', style: _smallBold)),
                  SizedBox(width: 78, child: Text('金额', style: _smallBold)),
                ],
              ),
              const Divider(color: Color(0x66171717)),
              for (final row in summary.rows) ...[
                _ReceiptRow(
                  label: row.label,
                  count: row.count,
                  amount: row.amount,
                  max: math.max(total, 1),
                ),
                const SizedBox(height: 4),
              ],
              const Divider(thickness: 2, color: Color(0xFF171717)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('TOTAL', style: _sectionTitle),
                  Text(summary.totalText, style: _sectionTitle),
                ],
              ),
              const SizedBox(height: 5),
              _ReceiptTrendStrip(points: summary.trend),
              const SizedBox(height: 6),
              CustomPaint(
                painter: _BarcodePainter(
                    seed: '${pet.id}-${metrics.period.label}-$total'),
                child: const SizedBox(height: 66, width: double.infinity),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Expanded(
                    child: Text('谢谢你认真记录每一次照顾。', style: _bodyBold),
                  ),
                  const SizedBox(width: 12),
                  _ReportQr(
                    data:
                        'haypet://insights/expense/${pet.id}?period=${metrics.period.label}',
                    size: 54,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventPoster extends StatelessWidget {
  const _EventPoster({required this.pet, required this.metrics});

  final Pet pet;
  final InsightMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final summary = buildEventReportSummary(metrics);
    final hidden =
        math.max(0, metrics.event.typeRanking.length - summary.rows.length);
    return _PosterBase(
      background: const Color(0xFFFFFDF3),
      radius: 0,
      border: false,
      child: CustomPaint(
        painter: _NotebookPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 34, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _PetAvatar(pet: pet, size: 46),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${metrics.period.label} ${pet.name} 的事件笔记',
                          maxLines: 2,
                          style: _sectionTitle,
                        ),
                        const SizedBox(height: 4),
                        Text(summary.headline, style: _smallMutedBold),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8DCDD),
                  border: Border.all(color: const Color(0xFF171717), width: 3),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('最常出现', style: _smallMutedBold),
                    const SizedBox(height: 8),
                    Text(summary.topEvent, style: _posterTitle),
                    Text(summary.topEventCount, style: _bodyBold),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _NotebookStat(
                      label: '事件',
                      value: summary.eventCountText,
                      color: const Color(0xFFE8F5D7),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _NotebookStat(
                      label: '打卡',
                      value: summary.checkinText,
                      color: const Color(0xFFE4ECFF),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _NotebookStat(
                      label: '完成率',
                      value: summary.completionText,
                      color: const Color(0xFFFFF1B8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final row in summary.rows)
                _EventProgressLine(
                  label: row.label,
                  value: row.countText,
                  percent: row.percent,
                ),
              if (hidden > 0)
                _EventRankLine(label: '其他事件', value: '$hidden 类', muted: true),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: _softBox(const Color(0xFFFFF1B8)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('打卡任务 ${metrics.event.taskCount} 个',
                        style: _smallMutedBold),
                    const SizedBox(height: 6),
                    Text('完成率 ${summary.completionText}', style: _bodyBold),
                    const SizedBox(height: 5),
                    Text(summary.analysis, style: _smallMuted),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const _DoodleTape(text: '这不是流水账，是你和它一起生活的边角料。'),
              const SizedBox(height: 18),
              _PosterQrFooter(
                text: '扫码回看事件',
                data:
                    'haypet://insights/event/${pet.id}?period=${metrics.period.label}',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SketchBox extends StatelessWidget {
  const _SketchBox({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _sketchDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(value, style: _posterTitle),
          const SizedBox(height: 8),
          Text(label, style: _smallBold),
        ],
      ),
    );
  }
}

class _ScaleDownContent extends StatelessWidget {
  const _ScaleDownContent({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return FittedBox(
          alignment: Alignment.topLeft,
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: constraints.maxWidth,
            child: child,
          ),
        );
      },
    );
  }
}

class _TwoColumnGrid extends StatelessWidget {
  const _TwoColumnGrid({
    required this.children,
    required this.itemHeight,
  });

  final List<Widget> children;
  final double itemHeight;
  static const double gap = 12;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      rows.add(
        SizedBox(
          height: itemHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: gap),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
      if (i + 2 < children.length) rows.add(const SizedBox(height: gap));
    }

    return Column(children: rows);
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: _softBox(const Color(0xFFE9F6F0)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _tinyMuted),
          const SizedBox(height: 3),
          Text(value, style: _smallBold),
        ],
      ),
    );
  }
}

class _LabelPill extends StatelessWidget {
  const _LabelPill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: _tinyBold),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.count,
    required this.amount,
    required this.max,
  });

  final String label;
  final int count;
  final double amount;
  final double max;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 88,
          bottom: 0,
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: math.max(0.12, amount / max),
            child: Container(height: 3, color: const Color(0xFF171717)),
          ),
        ),
        Row(
          children: [
            Expanded(child: Text(label, style: _bodyBold)),
            SizedBox(width: 48, child: Text('$count', style: _smallMuted)),
            SizedBox(
              width: 78,
              child: Text('¥${amount.toStringAsFixed(0)}', style: _bodyBold),
            ),
          ],
        ),
      ],
    );
  }
}

class _EventRankLine extends StatelessWidget {
  const _EventRankLine({
    required this.label,
    required this.value,
    this.muted = false,
  });

  final String label;
  final String value;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
              child: Text(label, style: muted ? _smallMutedBold : _bodyBold)),
          Text(value, style: muted ? _smallMutedBold : _bodyBold),
        ],
      ),
    );
  }
}

class _ReportBigNumber extends StatelessWidget {
  const _ReportBigNumber({
    required this.label,
    required this.value,
    required this.footnote,
  });

  final String label;
  final String value;
  final String footnote;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _smallMutedBold),
        const SizedBox(height: 8),
        Text(value, style: _posterTitle),
        const SizedBox(height: 4),
        Text(footnote, style: _smallBold),
      ],
    );
  }
}

class _StatusStamp extends StatelessWidget {
  const _StatusStamp({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.08,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0C9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF171717), width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.verified_outlined, size: 16),
            const SizedBox(width: 5),
            Text(text, style: _smallBold),
          ],
        ),
      ),
    );
  }
}

class _HealthGauge extends StatelessWidget {
  const _HealthGauge({required this.value, required this.label});

  final double value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _softBox(Colors.white.withValues(alpha: 0.68)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('健康区间观察', style: _bodyBold),
              Text(label, style: _smallMutedBold),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 16,
              child: Stack(
                children: [
                  const Row(
                    children: [
                      Expanded(child: ColoredBox(color: Color(0xFFFFE1DC))),
                      Expanded(child: ColoredBox(color: Color(0xFFDDF2E8))),
                      Expanded(child: ColoredBox(color: Color(0xFFFFE8B8))),
                    ],
                  ),
                  FractionallySizedBox(
                    widthFactor: normalizedPercent(value),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child:
                          Container(width: 5, color: const Color(0xFF171717)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('偏低', style: _tinyMuted),
              Text('稳定', style: _tinyMuted),
              Text('偏高', style: _tinyMuted),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReceiptSummaryCell extends StatelessWidget {
  const _ReceiptSummaryCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x33171717)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _tinyMuted),
          const SizedBox(height: 4),
          Text(value, style: _smallBold),
        ],
      ),
    );
  }
}

class _ReceiptTrendStrip extends StatelessWidget {
  const _ReceiptTrendStrip({required this.points});

  final List<InsightTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final maxValue = points.isEmpty
        ? 1.0
        : points
            .map((point) => point.value)
            .reduce(math.max)
            .clamp(1.0, double.infinity);
    return SizedBox(
      height: 34,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final point in points.take(12)) ...[
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: (point.value / maxValue).clamp(0.08, 1.0),
                  child: Container(color: const Color(0xFF171717)),
                ),
              ),
            ),
            const SizedBox(width: 3),
          ],
        ],
      ),
    );
  }
}

class _NotebookStat extends StatelessWidget {
  const _NotebookStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: label == '打卡' ? 0.04 : -0.03,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF171717), width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: _tinyBold),
            const SizedBox(height: 5),
            Text(value, style: _bodyBold),
          ],
        ),
      ),
    );
  }
}

class _EventProgressLine extends StatelessWidget {
  const _EventProgressLine({
    required this.label,
    required this.value,
    required this.percent,
  });

  final String label;
  final String value;
  final double percent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: _bodyBold)),
              Text(value, style: _bodyBold),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 7,
              value: normalizedPercent(percent),
              backgroundColor: const Color(0xFFE8E0CC),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFF171717)),
            ),
          ),
        ],
      ),
    );
  }
}

class _DoodleTape extends StatelessWidget {
  const _DoodleTape({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.66),
        border: Border.all(color: const Color(0x33171717)),
      ),
      child: Text(text, style: _bodyBold),
    );
  }
}

class _PosterQrFooter extends StatelessWidget {
  const _PosterQrFooter({required this.text, required this.data});

  final String text;
  final String data;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(text, style: _smallMutedBold),
        _ReportQr(data: data, size: 62),
      ],
    );
  }
}

class _ReportQr extends StatelessWidget {
  const _ReportQr({required this.data, this.size = 62});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x22171717)),
      ),
      child: QrImageView(
        data: data,
        semanticsLabel: '报告二维码：$data',
        version: QrVersions.auto,
        gapless: false,
        padding: EdgeInsets.zero,
        backgroundColor: Colors.white,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Color(0xFF111111),
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Color(0xFF111111),
        ),
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  const _LineChartPainter(this.points);

  final List<InsightTrendPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x1F171717)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height * 0.75),
        Offset(size.width, size.height * 0.75), grid);
    canvas.drawLine(Offset(0, size.height * 0.45),
        Offset(size.width, size.height * 0.45), grid);
    if (points.isEmpty) return;
    final values = points.map((p) => p.value).toList();
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final range = math.max(1.0, maxValue - minValue);
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? size.width / 2
          : i / (points.length - 1) * size.width;
      final y = size.height * 0.82 -
          ((points[i].value - minValue) / range) * size.height * 0.58;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final paint = Paint()
      ..color = const Color(0xFF109B73)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, paint);
    final dot = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final dotStroke = Paint()
      ..color = const Color(0xFF109B73)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? size.width / 2
          : i / (points.length - 1) * size.width;
      final y = size.height * 0.82 -
          ((points[i].value - minValue) / range) * size.height * 0.58;
      canvas
        ..drawCircle(Offset(x, y), 4, dot)
        ..drawCircle(Offset(x, y), 4, dotStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}

class _ReceiptPaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final fiber = Paint()
      ..color = const Color(0x0D111111)
      ..strokeWidth = 1;
    for (var y = 18.0; y < size.height; y += 18) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), fiber);
    }

    final crease = Paint()
      ..color = const Color(0x12111111)
      ..strokeWidth = 0.8;
    for (var x = 16.0; x < size.width; x += 42) {
      canvas.drawLine(Offset(x, 0), Offset(x + 18, size.height), crease);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _NotebookPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0x1F171717)
      ..strokeWidth = 1;
    for (var y = 34.0; y < size.height; y += 34) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final hole = Paint()..color = const Color(0xFFD4D1C5);
    for (var i = 0; i < 9; i++) {
      canvas.drawCircle(Offset(28 + i * 36, 20), 7, hole);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BarcodePainter extends CustomPainter {
  const _BarcodePainter({required this.seed});

  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF111111);
    var x = 24.0;
    for (var i = 0; i < 78; i++) {
      final code = seed.codeUnitAt(i % seed.length);
      final width = 1.0 + ((code + i) % 4);
      final height = i < 3 || i > 74 || i % 17 == 0 ? 62.0 : 52.0;
      canvas.drawRect(Rect.fromLTWH(x, 6, width, height), paint);
      x += width + 1;
      if (x > size.width - 24) break;
    }
    final textPainter = TextPainter(
      text: const TextSpan(
        text: '2 026065 005200',
        style: TextStyle(
          color: Color(0xFF333333),
          fontSize: 10,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset((size.width - textPainter.width) / 2, size.height - 14),
    );
  }

  @override
  bool shouldRepaint(covariant _BarcodePainter oldDelegate) {
    return oldDelegate.seed != seed;
  }
}

BoxDecoration _sketchDecoration() {
  return BoxDecoration(
    color: Colors.white.withValues(alpha: 0.58),
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: const Color(0xFF171717), width: 2),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.12),
        offset: const Offset(4, 5),
      ),
    ],
  );
}

BoxDecoration _softBox(Color color) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: const Color(0x14171717)),
  );
}

const _posterTitle = TextStyle(
  color: Color(0xFF171717),
  fontSize: 28,
  height: 1.08,
  fontWeight: FontWeight.w900,
);
const _sectionTitle = TextStyle(
  color: Color(0xFF171717),
  fontSize: 22,
  height: 1.1,
  fontWeight: FontWeight.w900,
);
const _bodyBold = TextStyle(
  color: Color(0xFF171717),
  fontSize: 13,
  height: 1.4,
  fontWeight: FontWeight.w900,
);
const _smallBold = TextStyle(
  color: Color(0xFF171717),
  fontSize: 12,
  fontWeight: FontWeight.w900,
);
const _smallMuted = TextStyle(
  color: Color(0xFF666666),
  fontSize: 11,
  fontWeight: FontWeight.w700,
);
const _smallMutedBold = TextStyle(
  color: Color(0xFF666666),
  fontSize: 12,
  fontWeight: FontWeight.w900,
);
const _tinyMuted = TextStyle(
  color: Color(0xFF66726D),
  fontSize: 10,
  fontWeight: FontWeight.w700,
);
const _tinyBold = TextStyle(
  color: Color(0xFF171717),
  fontSize: 10,
  fontWeight: FontWeight.w900,
);
const _captionBold = TextStyle(
  color: Color(0xFF171717),
  fontSize: 14,
  fontWeight: FontWeight.w900,
);
const _smallMono = TextStyle(
  color: Color(0xFF555555),
  fontSize: 11,
  fontWeight: FontWeight.w800,
);
const _receiptSmall = TextStyle(
  color: Color(0xFF777777),
  fontSize: 11,
  letterSpacing: 1.1,
  fontWeight: FontWeight.w800,
);
