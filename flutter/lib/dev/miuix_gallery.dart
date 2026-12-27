// Isolated M1 visual fixture. Never imported by the production app.
// Launch explicitly with: flutter run -d web-server -t lib/dev/miuix_gallery.dart
import 'package:flutter/material.dart';
import '../theme/miuix_preview.dart';
import '../widgets/common/preference_group.dart';

void main() => runApp(const MiuixGallery());

class MiuixGallery extends StatefulWidget {
  const MiuixGallery({super.key});
  @override
  State<MiuixGallery> createState() => _MiuixGalleryState();
}

class _MiuixGalleryState extends State<MiuixGallery> {
  ThemeMode mode = ThemeMode.light;
  bool english = false;
  double scale = 1;
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: hayPetMiuixPreviewTheme(Brightness.light),
        darkTheme: hayPetMiuixPreviewTheme(Brightness.dark),
        themeMode: mode,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: _GalleryPage(
          dark: mode == ThemeMode.dark,
          english: english,
          scale: scale,
          setDark: (value) =>
              setState(() => mode = value ? ThemeMode.dark : ThemeMode.light),
          setLanguage: () => setState(() => english = !english),
          setScale: () => setState(() => scale = scale == 1
              ? 1.3
              : scale == 1.3
                  ? 2
                  : 1),
        ),
      );
}

class _GalleryPage extends StatefulWidget {
  const _GalleryPage(
      {required this.dark,
      required this.english,
      required this.scale,
      required this.setDark,
      required this.setLanguage,
      required this.setScale});
  final bool dark, english;
  final double scale;
  final ValueChanged<bool> setDark;
  final VoidCallback setLanguage, setScale;
  @override
  State<_GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<_GalleryPage> {
  bool sync = true;
  String t(String zh, String en) => widget.english ? en : zh;

  void showPreviewDialog() => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t('同步设置', 'Sync settings')),
          content: Text(t('样板仅展示交互，未连接真实账号与同步。',
              'This fixture demonstrates controls only. No account or sync is connected.')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t('取消', 'Cancel'))),
            FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t('确定', 'OK'))),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('HeyPet'),
        actions: [
          IconButton(
              tooltip: t('切换主题', 'Toggle theme'),
              icon: Icon(widget.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined),
              onPressed: () => widget.setDark(!widget.dark)),
          IconButton(
              tooltip: t('切换语言', 'Toggle language'),
              icon: const Icon(Icons.translate),
              onPressed: widget.setLanguage),
          IconButton(
              tooltip: t('文本缩放', 'Text scale'),
              icon: const Icon(Icons.text_fields),
              onPressed: widget.setScale),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(t('设置', 'Settings'),
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                    t('M1 设计样板 · 仅视觉与交互',
                        'M1 design fixture · visual controls only'),
                    style: TextStyle(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 20),
                if (MediaQuery.sizeOf(context).width < 380 &&
                    widget.scale >= 1.3)
                  HayPetPreferenceGroup(children: [
                    HayPetPreferenceTile(
                      title: t('宠物档案', 'Pet profile'),
                      summary: t('成长记录与陪伴', 'Growth diary & companionship'),
                      icon: Icons.pets,
                      onTap: showPreviewDialog,
                    ),
                  ])
                else
                  Card(
                      child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      CircleAvatar(
                          radius: 26,
                          backgroundColor: scheme.primaryContainer,
                          child: Icon(Icons.pets,
                              color: scheme.onPrimaryContainer)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(t('宠物档案', 'Pet profile'),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            Text(t('成长记录与陪伴', 'Growth diary & companionship'),
                                style:
                                    TextStyle(color: scheme.onSurfaceVariant)),
                          ])),
                      IconButton(
                          tooltip: t('查看档案', 'Open profile'),
                          onPressed: showPreviewDialog,
                          icon: const Icon(Icons.chevron_right_rounded)),
                    ]),
                  )),
                const SizedBox(height: 20),
                HayPetPreferenceGroup(
                    title: t('账号与数据', 'Account and data'),
                    children: [
                      HayPetPreferenceTile(
                          title: t('应用锁', 'App lock'),
                          summary:
                              t('生物识别和自动锁定', 'Biometrics and automatic lock'),
                          icon: Icons.fingerprint,
                          onTap: showPreviewDialog),
                      HayPetPreferenceSwitch(
                          title: t('云同步', 'Cloud sync'),
                          summary: t(
                              '状态变化仅在样板内', 'Changes are local to the fixture'),
                          icon: Icons.cloud_outlined,
                          value: sync,
                          onChanged: (value) => setState(() => sync = value)),
                      HayPetPreferenceTile(
                          title: t('同步与备份', 'Sync and backup'),
                          summary:
                              t('查看同步状态和恢复入口', 'Status and recovery entry'),
                          icon: Icons.sync,
                          onTap: showPreviewDialog),
                    ]),
                const SizedBox(height: 20),
                HayPetPreferenceGroup(
                    title: t('个性化', 'Preferences'),
                    children: [
                      HayPetPreferenceSwitch(
                          title: t('深色模式', 'Dark mode'),
                          icon: Icons.dark_mode_outlined,
                          value: widget.dark,
                          onChanged: widget.setDark),
                      HayPetPreferenceTile(
                          title: t('语言', 'Language'),
                          summary: widget.english ? 'English' : '简体中文',
                          icon: Icons.language,
                          onTap: widget.setLanguage),
                      HayPetPreferenceTile(
                          title: t('文字大小', 'Text size'),
                          summary: '${widget.scale}×',
                          icon: Icons.text_fields,
                          onTap: widget.setScale),
                      HayPetPreferenceTile(
                          title: t('暂不可用', 'Unavailable'),
                          summary: t('禁用状态样例', 'Disabled state'),
                          icon: Icons.lock_outline,
                          enabled: false,
                          onTap: showPreviewDialog),
                    ]),
                const SizedBox(height: 20),
                TextField(
                    decoration: InputDecoration(
                        labelText: t('搜索设置', 'Search settings'),
                        prefixIcon: const Icon(Icons.search))),
                const SizedBox(height: 12),
                FilledButton(
                    onPressed: showPreviewDialog,
                    child: Text(t('预览弹窗', 'Preview dialog'))),
                const SizedBox(height: 8),
                OutlinedButton(
                    onPressed: null, child: Text(t('禁用按钮', 'Disabled button'))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
