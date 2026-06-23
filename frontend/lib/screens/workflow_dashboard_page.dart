import 'package:flutter/material.dart';

import '../services/workflow_service.dart';
import '../theme/app_colors.dart';

class WorkflowDashboardPage extends StatefulWidget {
  const WorkflowDashboardPage({super.key});

  @override
  State<WorkflowDashboardPage> createState() => _WorkflowDashboardPageState();
}

class _WorkflowDashboardPageState extends State<WorkflowDashboardPage> {
  static const List<String> _projects = ['mediguide', 'talentmatch'];
  static const List<String> _tasks = ['develop', 'audit', 'refactor', 'release', 'monitor', 'research'];

  String _project = _projects.first;
  String _task = _tasks.first;
  double _duration = 4;
  bool _loading = false;
  List<dynamic> _workflows = [];
  String? _error;
  String? _logs;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final workflows = await WorkflowService.getStatus();
      setState(() => _workflows = workflows);
    } catch (e) {
      setState(() => _error = '获取状态失败：$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await WorkflowService.startWorkflow(
        project: _project,
        task: _task,
        durationHours: _duration,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已启动：${result['workflow_id']}')),
        );
      }
      await _refreshStatus();
    } catch (e) {
      setState(() => _error = '启动失败：$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _stop(String workflowId) async {
    setState(() => _loading = true);
    try {
      await WorkflowService.stopWorkflow(workflowId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已停止')),
        );
      }
      await _refreshStatus();
    } catch (e) {
      setState(() => _error = '停止失败：$e');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _showLogs(String workflowId, String component) async {
    try {
      final data = await WorkflowService.getLogs(workflowId, component);
      setState(() => _logs = data['content']?.toString() ?? '空日志');
      if (mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: AppColors.cardBg,
          builder: (_) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.6,
            builder: (_, controller) => Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$workflowId / $component',
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: controller,
                      child: Text(
                        _logs ?? '',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, fontFamily: 'monospace'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _error = '获取日志失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.scaffoldBg,
        foregroundColor: AppColors.textPrimary,
        title: const Text('AI 工作流'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshStatus,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildControlCard(),
              const SizedBox(height: 20),
              _buildWorkflowList(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControlCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('启动新工作流', style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          _buildDropdown('项目', _project, _projects, (v) => setState(() => _project = v)),
          const SizedBox(height: 12),
          _buildDropdown('任务', _task, _tasks, (v) => setState(() => _task = v)),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('时长（小时）', style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
              Expanded(
                child: Slider(
                  value: _duration,
                  min: 0.5,
                  max: 8,
                  divisions: 15,
                  label: _duration.toStringAsFixed(1),
                  activeColor: AppColors.primary,
                  onChanged: (v) => setState(() => _duration = v),
                ),
              ),
              Text(_duration.toStringAsFixed(1), style: const TextStyle(color: AppColors.textPrimary, fontSize: 14)),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Color(0xFFEF4444), fontSize: 13)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _loading ? null : _start,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: _loading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('启动 AI 工作流'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown(String label, String value, List<String> items, ValueChanged<String> onChanged) {
    return Row(
      children: [
        SizedBox(width: 60, child: Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 14))),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.inputBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                dropdownColor: AppColors.inputBg,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                iconEnabledColor: AppColors.primary,
                items: items.map((item) => DropdownMenuItem(value: item, child: Text(item))).toList(),
                onChanged: (v) {
                  if (v != null) onChanged(v);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWorkflowList() {
    if (_workflows.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('暂无运行中的工作流', style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('运行中', style: TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        ..._workflows.map((w) {
          final sessions = (w['sessions'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${w['display_name']} / ${w['task']}',
                        style: const TextStyle(color: AppColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (w['running'] == true) ? const Color(0xFF22C55E).withAlpha(30) : AppColors.textSecondary.withAlpha(30),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        (w['running'] == true) ? '运行中' : '已停止',
                        style: TextStyle(
                          color: (w['running'] == true) ? const Color(0xFF22C55E) : AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(w['workflow_id']?.toString() ?? '', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: sessions.map((s) {
                    return Chip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: (s['running'] == true) ? const Color(0xFF22C55E).withAlpha(40) : AppColors.textSecondary.withAlpha(40),
                      side: BorderSide.none,
                      label: Text(
                        '${s['name']} ${(s['running'] == true) ? '●' : '○'}',
                        style: TextStyle(
                          color: (s['running'] == true) ? const Color(0xFF22C55E) : AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => _stop(w['workflow_id']?.toString() ?? ''),
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFFEF4444)),
                      child: const Text('停止'),
                    ),
                    ...['claude', 'opencode', 'codex', 'monitor'].map((c) => TextButton(
                      onPressed: () => _showLogs(w['workflow_id']?.toString() ?? '', c),
                      child: Text(c, style: const TextStyle(fontSize: 12)),
                    )),
                  ],
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}