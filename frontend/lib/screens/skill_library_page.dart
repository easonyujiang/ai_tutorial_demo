import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../models/tutorial.dart';
import '../services/tutorial_service.dart';
import 'skill_editor_page.dart';

class SkillLibraryPage extends StatefulWidget {
  final Future<void> Function(Tutorial tutorial, String? sessionId) onStartTutorial;

  const SkillLibraryPage({super.key, required this.onStartTutorial});

  @override
  State<SkillLibraryPage> createState() => _SkillLibraryPageState();
}

class _SkillLibraryPageState extends State<SkillLibraryPage> {
  List<Map<String, dynamic>> _skills = [];
  bool _loading = true;
  String? _error;
  String _query = '';
  bool _seeding = false;

  @override
  void initState() {
    super.initState();
    _loadSkills();
  }

  Future<void> _loadSkills() async {
    setState(() { _loading = true; _error = null; });
    try {
      final service = TutorialService(baseUrl: AppConfig.backendUrl);
      final skills = await service.fetchSkills();
      skills.sort((a, b) {
        final av = ((a['video_url'] ?? '') as String).isNotEmpty ? 1 : 0;
        final bv = ((b['video_url'] ?? '') as String).isNotEmpty ? 1 : 0;
        if (av != bv) return bv - av;
        final at = (a['updated_at'] ?? a['created_at'] ?? '') as String;
        final bt = (b['updated_at'] ?? b['created_at'] ?? '') as String;
        return bt.compareTo(at);
      });
      if (mounted) setState(() { _skills = skills; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _seedCloudSkills() async {
    if (_seeding) return;
    setState(() => _seeding = true);
    try {
      final service = TutorialService(baseUrl: AppConfig.backendUrl);
      final created = await service.seedDemoSkills();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(created > 0 ? '已初始化 $created 条演示技能' : '演示技能已就绪'),
          backgroundColor: const Color(0xFF22C55E),
        ),
      );
      await _loadSkills();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('初始化失败：$e')),
      );
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  List<Map<String, dynamic>> _filteredSkills() {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _skills;
    return _skills.where((s) {
      final title = ((s['title'] ?? '') as String).toLowerCase();
      final desc = ((s['description'] ?? '') as String).toLowerCase();
      final pkg = ((s['launch_package'] ?? '') as String).toLowerCase();
      return title.contains(q) || desc.contains(q) || pkg.contains(q);
    }).toList();
  }

  void _startSkill(Map<String, dynamic> skillData) {
    final rawSteps = skillData['steps'] as List? ?? [];
    final steps = rawSteps.asMap().entries.map<TutorialStep>((entry) {
      final idx = entry.key;
      final s = entry.value as Map<String, dynamic>;
      return TutorialStep(
        index: idx,
        instruction: (s['instruction'] ?? '') as String,
        targetText: (s['target_text'] ?? '') as String,
        targetDescription: (s['target_description'] ?? '') as String,
        targetType: (s['target_type'] ?? 'text') as String,
        pageDescription: (s['page_description'] ?? '') as String,
        screenshot: (s['screenshot'] ?? '') as String,
      );
    }).toList();

    final tutorial = Tutorial(
      id: (skillData['id'] ?? '') as String,
      title: (skillData['title'] ?? '') as String,
      steps: steps,
      launchPackage: (skillData['launch_package'] ?? '') as String,
      launchActivity: (skillData['launch_activity'] ?? '') as String,
      policyBasis: (skillData['policy_basis'] ?? '') as String,
    );

    widget.onStartTutorial(tutorial, tutorial.id);
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final isCompact = screenW < 380;

    return SafeArea(
      child: Stack(
        children: [
          Column(
            children: [
              // Header — collapses to two rows on narrow screens
              Padding(
                padding: EdgeInsets.fromLTRB(isCompact ? 10 : 20, 8, isCompact ? 10 : 20, 2),
                child: isCompact ? _buildCompactHeader() : _buildWideHeader(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: '搜索技能',
                    hintStyle: const TextStyle(color: Color(0xFF5A5A8A), fontSize: 12),
                    prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF6A6A9A)),
                    filled: true,
                    fillColor: const Color(0xFF12122A),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ),
              Expanded(child: _buildBody()),
            ],
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              backgroundColor: const Color(0xFF667EEA),
              onPressed: () => _navigateToEditor(),
              child: const Icon(Icons.add, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWideHeader() {
    return Row(
      children: [
        Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu, color: Color(0xFF8A8AB0), size: 20),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
        ),
        const SizedBox(width: 4),
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF667EEA), Color(0xFF764BA2)]),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.bookmark, color: Colors.white, size: 18),
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('技能库', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              Text('云端预置教程', style: TextStyle(color: Color(0xFF6A6A9A), fontSize: 10)),
            ],
          ),
        ),
        _headerButton(Icons.rocket_launch, '导入', _importDemo),
        const SizedBox(width: 4),
        _headerButton(_seeding ? Icons.hourglass_top : Icons.cloud_download, '初始化', _seeding ? null : _seedCloudSkills),
        const SizedBox(width: 4),
        _headerButton(Icons.refresh, '刷新', _loadSkills),
      ],
    );
  }

  Widget _buildCompactHeader() {
    return Column(
      children: [
        Row(
          children: [
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu, color: Color(0xFF8A8AB0), size: 20),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
            ),
            const SizedBox(width: 4),
            Container(
              width: 30, height: 30,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF667EEA), Color(0xFF764BA2)]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.bookmark, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 6),
            const Text('技能库', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
            const Spacer(),
            PopupMenuButton<String>(
              iconColor: const Color(0xFF8A8AB0),
              onSelected: (v) {
                if (v == 'import') _importDemo();
                if (v == 'seed') _seedCloudSkills();
                if (v == 'refresh') _loadSkills();
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'import', child: Text('演示导入', style: TextStyle(fontSize: 13))),
                const PopupMenuItem(value: 'seed', child: Text('云端初始化', style: TextStyle(fontSize: 13))),
                const PopupMenuItem(value: 'refresh', child: Text('刷新', style: TextStyle(fontSize: 13))),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _headerButton(IconData icon, String label, VoidCallback? onPressed) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: onPressed != null ? const Color(0xFF667EEA) : const Color(0xFF4A4A7A)),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(color: onPressed != null ? const Color(0xFF8A8AB0) : const Color(0xFF4A4A7A), fontSize: 9)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF667EEA)));
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, color: Color(0xFF3A3A6A), size: 48),
            const SizedBox(height: 12),
            Text('加载失败', style: TextStyle(color: Color(0xFF6A6A9A), fontSize: 14)),
            const SizedBox(height: 4),
            Text(_error!, style: TextStyle(color: Color(0xFF5A5A8A), fontSize: 11), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextButton(onPressed: _loadSkills, child: const Text('重试')),
          ],
        ),
      );
    }
    if (_skills.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined, color: Color(0xFF3A3A6A), size: 64),
            SizedBox(height: 16),
            Text('暂无云端技能', style: TextStyle(color: Color(0xFF5A5A8A), fontSize: 15)),
            SizedBox(height: 6),
            Text('在 Web 控制台创建技能后点击刷新', style: TextStyle(color: Color(0xFF3A3A6A), fontSize: 13)),
          ],
        ),
      );
    }

    final filtered = _filteredSkills();
    if (filtered.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, color: Color(0xFF3A3A6A), size: 56),
            SizedBox(height: 12),
            Text('没有匹配的技能', style: TextStyle(color: Color(0xFF5A5A8A), fontSize: 14)),
            SizedBox(height: 6),
            Text('换个关键词试试', style: TextStyle(color: Color(0xFF3A3A6A), fontSize: 12)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      itemCount: filtered.length,
      itemBuilder: (_, i) => _buildSkillCard(filtered[i]),
    );
  }

  Widget _buildSkillCard(Map<String, dynamic> skill) {
    final title = (skill['title'] ?? '') as String;
    final desc = (skill['description'] ?? '') as String;
    final steps = (skill['steps'] as List? ?? []);
    final iconSteps = steps.where((s) => s['target_type'] == 'icon').length;
    final launchPkg = (skill['launch_package'] ?? '') as String;
    final appName = launchPkg.isNotEmpty ? launchPkg.split('.').last : '';
    final deviceList = (skill['device_allowlist'] ?? '') as String;
    final osList = (skill['os_allowlist'] ?? '') as String;
    final videoUrl = (skill['video_url'] ?? '') as String;

    return Card(
      color: const Color(0xFF1A1A35),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _startSkill(skill),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                  if (appName.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF667EEA).withAlpha(30),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(appName, style: const TextStyle(color: Color(0xFF667EEA), fontSize: 11)),
                    ),
                ],
              ),
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(desc, style: const TextStyle(color: Color(0xFF6A6A9A), fontSize: 12)),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 4, runSpacing: 4,
                children: [
                  _infoChip('${steps.length} 步骤', Icons.format_list_numbered),
                  if (iconSteps > 0) _infoChip('$iconSteps 图标识别', Icons.auto_awesome),
                  if (appName.isNotEmpty) _infoChip(appName, Icons.phone_android),
                  if (deviceList.isNotEmpty) _infoChip(deviceList, Icons.devices),
                  if (osList.isNotEmpty) _infoChip('Android $osList', Icons.android),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                steps.take(4).toList().asMap().entries.map((e) {
                  final s = (e.value as Map).cast<String, dynamic>();
                  final summary = (s['target_description'] ?? s['target_text'] ?? s['instruction'] ?? '') as String;
                  return '${e.key + 1}. $summary';
                }).join('  ⟶  '),
                style: const TextStyle(color: Color(0xFF4A4A7A), fontSize: 11),
                maxLines: 2, overflow: TextOverflow.ellipsis,
              ),
              if (videoUrl.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.videocam, size: 14, color: Color(0xFF8A8AB0)),
                    const SizedBox(width: 6),
                    const Text('已绑定演示视频', style: TextStyle(color: Color(0xFF8A8AB0), fontSize: 11)),
                    const Spacer(),
                    TextButton(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: videoUrl));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已复制视频链接')),
                        );
                      },
                      child: const Text('复制链接', style: TextStyle(color: Color(0xFF667EEA), fontSize: 11)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A4A),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: const Color(0xFF8A8AB0)),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(color: Color(0xFF8A8AB0), fontSize: 11)),
        ],
      ),
    );
  }

  Future<void> _navigateToEditor() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const SkillEditorPage()),
    );
    if (result == true) _loadSkills();
  }

  Future<void> _importDemo() async {
    try {
      final service = TutorialService(baseUrl: AppConfig.backendUrl);
      final demos = await service.fetchDemos();
      if (!mounted) return;
      if (demos.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('暂无预分析演示数据，请先在后端执行 pre-analyze')),
        );
        return;
      }
      final selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('选择演示视频导入', style: TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF1A1A35),
          children: demos.map((d) => SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(d),
            child: Text('${d['title']}', style: const TextStyle(color: Color(0xFF8A8AB0))),
          )).toList(),
        ),
      );
      if (selected != null && mounted) {
        final result = await Navigator.of(context).push<bool>(
          MaterialPageRoute(builder: (_) => SkillEditorPage(prefillDemo: selected)),
        );
        if (result == true) _loadSkills();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('加载失败：$e')),
        );
      }
    }
  }
}
