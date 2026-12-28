import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../models/pet.dart';
import '../../models/photo.dart';
import '../../utils/insights_metrics.dart';
import '../../utils/media_resolver.dart';
import '../../utils/report_summaries.dart';
import '../../widgets/common/media_image.dart';
import '../../widgets/common/pet_avatar.dart';
import 'report_print_dialog.dart';

class AnnualReportStoryScreen extends StatefulWidget {
  const AnnualReportStoryScreen({
    super.key,
    required this.pet,
    required this.metrics,
    required this.year,
    this.photos = const [],
  });

  final Pet pet;
  final InsightMetrics metrics;
  final int year;
  final List<PetPhoto> photos;

  static Future<void> show(
    BuildContext context, {
    required Pet pet,
    required InsightMetrics metrics,
    required int year,
    List<PetPhoto> photos = const [],
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AnnualReportStoryScreen(
          pet: pet,
          metrics: metrics,
          year: year,
          photos: photos,
        ),
      ),
    );
  }

  @override
  State<AnnualReportStoryScreen> createState() =>
      _AnnualReportStoryScreenState();
}

class _AnnualReportStoryScreenState extends State<AnnualReportStoryScreen> {
  final PageController _pageController = PageController();
  int _page = 0;
  double? _pointerStartY;
  bool _dragHandled = false;

  late final WeightReportSummary _weight =
      buildWeightReportSummary(widget.metrics);
  late final ExpenseReportSummary _expense =
      buildExpenseReportSummary(widget.metrics);
  late final EventReportSummary _event =
      buildEventReportSummary(widget.metrics);

  List<_AnnualStoryPage> get _pages => [
        _AnnualStoryPage(
          keyName: 'cover',
          kicker: '年度回顾',
          title: '${widget.pet.name} 的 ${widget.year} 成长小传',
          body: '这一年，体重、照顾、事件和照片被整理成了一本会翻页的手账。',
          accent: const Color(0xFFFFC857),
          builder: _buildCover,
        ),
        _AnnualStoryPage(
          keyName: 'overview',
          kicker: '小脚印总览',
          title: '留下了 ${widget.metrics.totalRecords} 个生活片段',
          body:
              '${widget.metrics.activeDays} 天有记录，${_weight.sampleText}体重、${widget.metrics.expense.records.length} 笔花费、${widget.metrics.event.records.length} 件事件拼出了这一年。',
          accent: const Color(0xFF8FC7F2),
          builder: _buildOverview,
        ),
        _AnnualStoryPage(
          keyName: 'rhythm',
          kicker: '月份节奏',
          title: '哪几个月最常被记起',
          body: '记录不是平均发生的，活跃月份会在这里变成一条起伏的手绘节奏线。',
          accent: const Color(0xFFB9A8EF),
          builder: _buildRhythm,
        ),
        _AnnualStoryPage(
          keyName: 'weight',
          kicker: '体重脉搏',
          title: _weight.headline,
          body: _weight.analysis,
          accent: const Color(0xFF79D6A3),
          builder: _buildWeight,
        ),
        _AnnualStoryPage(
          keyName: 'expense',
          kicker: '照顾账本',
          title: _expense.headline,
          body: _expense.analysis,
          accent: const Color(0xFFF5D56A),
          builder: _buildExpense,
        ),
        _AnnualStoryPage(
          keyName: 'events',
          kicker: '事件地图',
          title: _event.headline,
          body: _event.analysis,
          accent: const Color(0xFFEE9AB0),
          builder: _buildEvents,
        ),
        _AnnualStoryPage(
          keyName: 'album',
          kicker: '相册接触印样',
          title: '把附件也算进回忆里',
          body: '这一年的照片和记录图片附件，会按真实记录整理成一页接触印样。',
          accent: const Color(0xFFA8DADC),
          builder: _buildAlbum,
        ),
        _AnnualStoryPage(
          keyName: 'finale',
          kicker: '年度称号',
          title: _annualTitle,
          body: '谢谢你把普通日子认真保存下来。最后，把这一年打印成一张可以分享的年度海报。',
          accent: const Color(0xFFFFA264),
          builder: _buildFinale,
        ),
      ];

  String get _annualTitle {
    if (widget.metrics.expense.categoryRanking.isNotEmpty) {
      return '${widget.metrics.expense.categoryRanking.first.label}补给官';
    }
    if (widget.metrics.event.typeRanking.isNotEmpty) {
      return '${widget.metrics.event.typeRanking.first.label}记录员';
    }
    if (widget.metrics.weight.hasData) return '健康观察员';
    return '成长记录员';
  }

  List<PetPhoto> get _imagePhotos =>
      widget.photos.where((photo) => photo.type == 'image').toList();

  Future<void> _openPoster() async {
    await ReportPrintDialog.show(
      context,
      kind: FlutterReportKind.annual,
      pet: widget.pet,
      metrics: widget.metrics,
      year: widget.year,
      annualTitle: _annualTitle,
      annualPhotoCount: _imagePhotos.length,
    );
  }

  void _jump(int page) {
    if (page < 0 || page >= _pages.length || page == _page) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final startY = _pointerStartY;
    if (startY == null || _dragHandled) return;
    final delta = event.position.dy - startY;
    if (delta.abs() < 64) return;
    _dragHandled = true;
    if (delta < 0) {
      _jump(_page + 1);
    } else {
      _jump(_page - 1);
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    final startY = _pointerStartY;
    final alreadyHandled = _dragHandled;
    _pointerStartY = null;
    _dragHandled = false;
    if (startY == null || alreadyHandled) return;
    final delta = event.position.dy - startY;
    if (delta.abs() < 64) return;
    if (delta < 0) {
      _jump(_page + 1);
    } else {
      _jump(_page - 1);
    }
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (event.scrollDelta.dy > 20) {
      _jump(_page + 1);
    } else if (event.scrollDelta.dy < -20) {
      _jump(_page - 1);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    final current = pages[_page];
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EC),
      body: SafeArea(
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (event) {
            _pointerStartY = event.position.dy;
            _dragHandled = false;
          },
          onPointerMove: _handlePointerMove,
          onPointerUp: _handlePointerUp,
          onPointerCancel: (_) {
            _pointerStartY = null;
            _dragHandled = false;
          },
          onPointerSignal: _handlePointerSignal,
          child: Stack(
            children: [
              const Positioned.fill(child: _GridPaperBackground()),
              Positioned.fill(
                child: PageView.builder(
                  controller: _pageController,
                  scrollDirection: Axis.vertical,
                  itemCount: pages.length,
                  onPageChanged: (value) => setState(() => _page = value),
                  itemBuilder: (context, index) {
                    final page = pages[index];
                    return _StoryPageFrame(
                      page: page,
                      child: page.builder(context),
                    );
                  },
                ),
              ),
              Positioned(
                left: 16,
                top: 12,
                child: _RoundIconButton(
                  icon: Icons.close,
                  tooltip: '关闭年报',
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
              Positioned(
                right: 16,
                top: 12,
                child: _RoundIconButton(
                  icon: _page == pages.length - 1
                      ? Icons.ios_share
                      : Icons.arrow_forward,
                  tooltip: _page == pages.length - 1 ? '生成年度海报' : '下一页',
                  onTap: () {
                    if (_page == pages.length - 1) {
                      _openPoster();
                    } else {
                      _jump(_page + 1);
                    }
                  },
                ),
              ),
              Positioned(
                top: 14,
                left: 76,
                right: 76,
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border:
                          Border.all(color: const Color(0xFF1D1D1B), width: 2),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          offset: Offset(3, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (MediaQuery.textScalerOf(context).scale(14) <
                              21) ...[
                            const Icon(Icons.calendar_month, size: 16),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                              child: Text(
                            '${widget.year} 年度小传',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1D1D1B),
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          )),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 18,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ProgressDots(
                      count: pages.length,
                      active: _page,
                      color: current.accent,
                      onTap: _jump,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _page == pages.length - 1 ? '生成年度海报' : '滑动继续',
                      style: TextStyle(
                        color: const Color(0xFF1D1D1B).withValues(alpha: 0.55),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCover(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 220,
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E8),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF1D1D1B), width: 3),
                ),
              ),
              PetAvatar(pet: widget.pet, size: 112),
              const Positioned(
                left: 22,
                top: 42,
                child: _Sticker(text: '成长中', tilt: -0.13),
              ),
              Positioned(
                right: 10,
                bottom: 50,
                child: _Sticker(text: '${widget.year}', tilt: 0.12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _PaperTicket(
          title: 'HeyPet 年度手账',
          value: _annualTitle,
          icon: Icons.auto_awesome,
        ),
      ],
    );
  }

  Widget _buildOverview(BuildContext context) {
    final stats = [
      ('活跃天', '${widget.metrics.activeDays}'),
      ('体重', '${widget.metrics.weight.records.length}'),
      ('花费', '${widget.metrics.expense.records.length}'),
      ('事件', '${widget.metrics.event.records.length}'),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 230,
          height: 230,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFBEE2FF),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF1D1D1B), width: 3),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('这一年', style: _smallCaps),
              Text(
                '${widget.metrics.totalRecords}',
                style: const TextStyle(
                  color: Color(0xFF1D1D1B),
                  fontSize: 76,
                  fontWeight: FontWeight.w900,
                  height: 0.95,
                ),
              ),
              const Text('生活片段', style: _smallCaps),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (final stat in stats) _StatPill(label: stat.$1, value: stat.$2),
          ],
        ),
      ],
    );
  }

  Widget _buildRhythm(BuildContext context) {
    final monthly = _monthlyCounts();
    final maxValue = monthly.reduce(math.max).clamp(1, 999);
    return _PanelCard(
      child: SizedBox(
        height: 290,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('12 个月记录节奏', style: _panelTitle),
            const SizedBox(height: 18),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < monthly.length; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            AnimatedContainer(
                              duration: Duration(milliseconds: 280 + i * 24),
                              height: 28 + monthly[i] / maxValue * 150,
                              decoration: BoxDecoration(
                                color: i.isEven
                                    ? const Color(0xFFFFC857)
                                    : const Color(0xFF8FC7F2),
                                border: Border.all(
                                  color: const Color(0xFF1D1D1B),
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${i + 1}',
                              style: const TextStyle(
                                color: Color(0xFF1D1D1B),
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeight(BuildContext context) {
    return _PanelCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _MiniMetric(label: '最新', value: _weight.latestText),
              const SizedBox(width: 10),
              _MiniMetric(label: '变化', value: _weight.changeText),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 140,
            child: CustomPaint(
              painter: _TrendPainter(
                points: _weight.trend,
                color: const Color(0xFF17A77A),
              ),
              child: const SizedBox.expand(),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatPill(label: '样本', value: _weight.sampleText),
              _StatPill(label: '均值', value: _weight.averageText),
              _StatPill(label: '区间', value: _weight.rangeText),
              _StatPill(label: '状态', value: _weight.status),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExpense(BuildContext context) {
    return _PanelCard(
      paper: const Color(0xFFFFFCF1),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('CARE RECEIPT', style: _smallCaps),
              Text(_expense.receiptNo, style: _mutedText),
            ],
          ),
          const Divider(height: 24, color: Color(0xFF1D1D1B), thickness: 2),
          for (final row in _expense.rows.take(5)) ...[
            Row(
              children: [
                Expanded(
                  child: Text(row.label, style: _receiptText),
                ),
                Text('${row.count}', style: _receiptText),
                const SizedBox(width: 24),
                SizedBox(
                  width: 58,
                  child: Text(
                    row.amountText,
                    textAlign: TextAlign.right,
                    style: _receiptText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: math.max(0.12, row.percent),
                child: Container(
                  height: 4,
                  color: const Color(0xFF1D1D1B),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const Divider(height: 22, color: Color(0xFF1D1D1B), thickness: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('TOTAL', style: _receiptTotal),
              Text(_expense.totalText, style: _receiptTotal),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 54,
            child: CustomPaint(
              painter: _BarcodePainter(seed: _expense.receiptNo),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEvents(BuildContext context) {
    return _PanelCard(
      paper: const Color(0xFFFFFBEA),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFF6D9DD),
                border: Border.all(color: const Color(0xFF1D1D1B), width: 3),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('最常出现', style: _mutedText),
                  Text(
                    _event.topEvent,
                    style: const TextStyle(
                      color: Color(0xFF1D1D1B),
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(_event.topEventCount, style: _receiptText),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          for (final row in _event.rows.take(5)) ...[
            Row(
              children: [
                Expanded(child: Text(row.label, style: _receiptText)),
                Text(row.countText, style: _receiptText),
              ],
            ),
            const Divider(height: 16, color: Color(0x661D1D1B)),
          ],
          _PaperTicket(
            title: '打卡任务 ${_event.taskText}',
            value: '完成率 ${_event.completionText}',
            icon: Icons.check_circle_outline,
          ),
        ],
      ),
    );
  }

  Widget _buildAlbum(BuildContext context) {
    final attachments = <String>{
      ..._imagePhotos.map((photo) => photo.url),
      ...widget.metrics.weight.records.expand((record) => record.images),
      ...widget.metrics.expense.records.expand((record) => record.images),
      ...widget.metrics.event.records.expand((record) => record.images),
    }.where(_isImageAttachment).toList();
    final attachmentCount = attachments.length;
    final cells = math.max(6, math.min(12, attachmentCount + 6));
    return _PanelCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('图片回忆 $attachmentCount', style: _panelTitle),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              final filled = index < attachmentCount;
              final resolved = filled ? attachments[index] : null;
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: filled
                      ? const Color(0xFFE4F0FF)
                      : const Color(0xFFF4F0E8),
                  border: Border.all(
                    color: const Color(0xFF1D1D1B),
                    width: filled ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: resolved != null
                      ? MediaImage(
                          resolved,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.broken_image_outlined,
                            color: Color(0xFF1D1D1B),
                          ),
                        )
                      : Icon(
                          filled
                              ? Icons.image_outlined
                              : Icons.add_photo_alternate_outlined,
                          color: const Color(0xFF1D1D1B)
                              .withValues(alpha: filled ? 0.8 : 0.25),
                        ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFinale(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 190,
          height: 190,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3CA),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF1D1D1B), width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x33000000), offset: Offset(8, 10)),
            ],
          ),
          child: const Icon(Icons.workspace_premium, size: 72),
        ),
        const SizedBox(height: 24),
        Text(
          _annualTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF1D1D1B),
            fontSize: 38,
            height: 1.05,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFFA264),
            foregroundColor: const Color(0xFF1D1D1B),
            minimumSize: const Size(220, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          onPressed: _openPoster,
          icon: const Icon(Icons.print),
          label: const Text(
            '生成年度海报',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }

  List<int> _monthlyCounts() {
    final values = List<int>.filled(12, 0);
    for (final record in widget.metrics.weight.records) {
      final date = DateTime.tryParse(record.date);
      if (date != null) values[date.month - 1]++;
    }
    for (final record in widget.metrics.expense.records) {
      final date = DateTime.tryParse(record.date);
      if (date != null) values[date.month - 1]++;
    }
    for (final record in widget.metrics.event.records) {
      final date = DateTime.tryParse(record.date);
      if (date != null) values[date.month - 1]++;
    }
    return values;
  }
}

bool _isImageAttachment(String value) {
  final url = value.trim();
  if (url.isEmpty || isVideoMedia(url)) return false;
  final lower = url.toLowerCase();
  if (lower.startsWith('data:')) return lower.startsWith('data:image/');
  final path = Uri.tryParse(url)?.path.toLowerCase() ?? lower;
  final extension = path.split('.').last;
  return !const {'mp3', 'm4a', 'aac', 'wav', 'ogg', 'flac'}.contains(extension);
}

typedef _StoryBuilder = Widget Function(BuildContext context);

class _AnnualStoryPage {
  const _AnnualStoryPage({
    required this.keyName,
    required this.kicker,
    required this.title,
    required this.body,
    required this.accent,
    required this.builder,
  });

  final String keyName;
  final String kicker;
  final String title;
  final String body;
  final Color accent;
  final _StoryBuilder builder;
}

class _StoryPageFrame extends StatelessWidget {
  const _StoryPageFrame({
    required this.page,
    required this.child,
  });

  final _AnnualStoryPage page;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 760;
        final largeText = constraints.maxWidth < 380 &&
            MediaQuery.textScalerOf(context).scale(14) >= 21;
        return Padding(
          padding: EdgeInsets.fromLTRB(24,
              largeText ? 132 : (compact ? 84 : 96), 24, largeText ? 108 : 86),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Sticker(text: page.kicker, color: page.accent),
              SizedBox(height: compact ? 12 : 18),
              Text(
                page.title,
                maxLines: largeText ? 4 : 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: const Color(0xFF1D1D1B),
                  fontWeight: FontWeight.w900,
                  fontSize: largeText ? 22 : (compact ? 34 : 42),
                  height: 1.05,
                ),
              ),
              SizedBox(height: compact ? 10 : 14),
              Text(
                page.body,
                maxLines: largeText ? 5 : (compact ? 2 : 3),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: const Color(0xFF5F5B56),
                  fontWeight: FontWeight.w800,
                  fontSize: largeText ? 12.5 : (compact ? 14 : 16),
                  height: largeText ? 1.3 : 1.55,
                ),
              ),
              SizedBox(height: largeText ? 12 : (compact ? 18 : 34)),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: constraints.maxWidth - 48,
                      // The fixed paper illustration keeps its original geometry.
                      child: MediaQuery(
                          data: MediaQuery.of(context)
                              .copyWith(textScaler: TextScaler.noScaling),
                          child: child),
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

class _PanelCard extends StatelessWidget {
  const _PanelCard({
    required this.child,
    this.paper = Colors.white,
  });

  final Widget child;
  final Color paper;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: paper,
        border: Border.all(color: const Color(0xFF1D1D1B), width: 3),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), offset: Offset(6, 7)),
        ],
      ),
      child: child,
    );
  }
}

class _PaperTicket extends StatelessWidget {
  const _PaperTicket({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFF1D1D1B), width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF1D1D1B)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _mutedText),
                const SizedBox(height: 4),
                Text(value, style: _receiptText),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF7EF),
          border: Border.all(color: const Color(0xFF1D1D1B), width: 2),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: _mutedText),
            const SizedBox(height: 10),
            Text(value, style: _receiptTotal),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFF1D1D1B), width: 2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(
            color: Color(0xFF1D1D1B),
            fontWeight: FontWeight.w900,
            fontSize: 14,
          ),
          children: [
            TextSpan(text: '$label '),
            TextSpan(
              text: value,
              style: const TextStyle(color: Color(0xFFE57C23)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sticker extends StatelessWidget {
  const _Sticker({
    required this.text,
    this.color = Colors.white,
    this.tilt = 0,
  });

  final String text;
  final Color color;
  final double tilt;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: tilt,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: const Color(0xFF1D1D1B), width: 2),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(color: Color(0x22000000), offset: Offset(3, 4)),
          ],
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Color(0xFF1D1D1B),
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton(
      {required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon),
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)));
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({
    required this.count,
    required this.active,
    required this.color,
    required this.onTap,
  });

  final int count;
  final int active;
  final Color color;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0x331D1D1B), width: 2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            GestureDetector(
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == active ? 28 : 10,
                height: 10,
                decoration: BoxDecoration(
                  color: i == active ? color : const Color(0xFFDAD7D0),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GridPaperBackground extends StatelessWidget {
  const _GridPaperBackground();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _GridPainter());
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE2DED7)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.points,
    required this.color,
  });

  final List<InsightTrendPoint> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0x22000000)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (points.isEmpty) return;
    final values = points.map((point) => point.value).toList();
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final span = math.max(0.1, maxValue - minValue);
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? size.width / 2
          : size.width * i / (points.length - 1);
      final y =
          size.height - ((points[i].value - minValue) / span) * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 4, Paint()..color = color);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.color != color;
}

class _BarcodePainter extends CustomPainter {
  const _BarcodePainter({required this.seed});

  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF1D1D1B);
    var x = 0.0;
    for (var i = 0; x < size.width; i++) {
      final code = seed.codeUnitAt(i % seed.length);
      final width = (code % 3 + 1).toDouble();
      final gap = (code % 2 + 1).toDouble();
      final height = size.height * (0.55 + (code % 5) * 0.09);
      canvas.drawRect(
        Rect.fromLTWH(x, size.height - height, width, height),
        paint,
      );
      x += width + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _BarcodePainter oldDelegate) =>
      oldDelegate.seed != seed;
}

const _smallCaps = TextStyle(
  color: Color(0xFF5F5B56),
  fontWeight: FontWeight.w900,
  fontSize: 13,
  letterSpacing: 0,
);

const _mutedText = TextStyle(
  color: Color(0xFF6F6A64),
  fontWeight: FontWeight.w800,
  fontSize: 13,
);

const _panelTitle = TextStyle(
  color: Color(0xFF1D1D1B),
  fontWeight: FontWeight.w900,
  fontSize: 19,
);

const _receiptText = TextStyle(
  color: Color(0xFF1D1D1B),
  fontWeight: FontWeight.w900,
  fontSize: 18,
);

const _receiptTotal = TextStyle(
  color: Color(0xFF1D1D1B),
  fontWeight: FontWeight.w900,
  fontSize: 28,
);
