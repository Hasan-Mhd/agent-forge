import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/curriculum/curriculum.dart';
import '../../data/persistence/settings_repository.dart';
import '../projects/data/projects.dart';
import 'recommendation.dart';

/// Three quick screens: welcome → current level → target role (+ plan).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;
  LearnerLevel? _level;
  TargetRole? _role;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool get _canContinue => switch (_page) {
        0 => true,
        1 => _level != null,
        _ => _role != null,
      };

  void _go(int page) {
    setState(() => _page = page);
    _pages.animateToPage(page, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  Future<void> _finish() async {
    final rec = recommendFor(_level!, _role!);
    await ref.read(settingsProvider.notifier).completeOnboarding(_level!, _role!);
    if (rec.startLessonId != Curriculum.allLessons.first.id) {
      ref.read(progressProvider.notifier).openLesson(rec.startLessonId);
    }
    if (mounted) context.go(Routes.roadmap);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 4,
                        margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                        decoration: BoxDecoration(
                          color: i <= _page ? AppColors.indigo : context.forge.surfaceHigh,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  const _Welcome(),
                  _ChoicePage<LearnerLevel>(
                    title: 'Where are you starting from?',
                    subtitle: 'We\'ll pick your first lesson. You can change this in Settings.',
                    options: LearnerLevel.values,
                    label: (l) => l.label,
                    description: (l) => l.description,
                    icon: (l) => switch (l) {
                      LearnerLevel.newcomer => Icons.emoji_objects_outlined,
                      LearnerLevel.developer => Icons.code,
                      LearnerLevel.practitioner => Icons.hub_outlined,
                    },
                    selected: _level,
                    onSelect: (l) => setState(() => _level = l),
                  ),
                  _RolePage(
                    level: _level,
                    selected: _role,
                    onSelect: (r) => setState(() => _role = r),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  if (_page > 0)
                    TextButton(onPressed: () => _go(_page - 1), child: const Text('Back'))
                  else
                    const SizedBox(width: 8),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: !_canContinue ? null : (_page < 2 ? () => _go(_page + 1) : _finish),
                    icon: Icon(_page < 2 ? Icons.arrow_forward : Icons.rocket_launch_outlined),
                    label: Text(_page == 0 ? 'Get started' : (_page < 2 ? 'Continue' : 'Start learning')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    const features = [
      (Icons.route, AppColors.indigo, '8 modules · 30 lessons', 'LLM foundations to deployment, with code you can copy.'),
      (Icons.science_outlined, AppColors.emerald, '6 offline labs', 'Debug prompts, pick architectures, tune RAG, hunt agent bugs.'),
      (Icons.rocket_launch_outlined, AppColors.amber, '6 portfolio projects', 'Checklists, README generator and resume bullets.'),
      (Icons.record_voice_over_outlined, AppColors.rose, 'Interview prep', '64 Q&A, system design, flashcards and mock interviews.'),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.centerLeft,
          child: Image.asset('assets/icon/icon.png', width: 64, height: 64),
        ),
        const SizedBox(height: 20),
        Text('AgentForge', style: t.displaySmall),
        const SizedBox(height: 8),
        Text(
          'From zero to hero as an AI Automation & Agents Engineer — on the 2026 stack, fully offline.',
          style: t.bodyLarge?.copyWith(color: context.forge.textMuted),
        ),
        const SizedBox(height: 28),
        for (final (icon, color, title, body) in features)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(title, style: t.titleSmall), Text(body, style: t.bodySmall)],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ChoicePage<T> extends StatelessWidget {
  const _ChoicePage({
    required this.title,
    required this.subtitle,
    required this.options,
    required this.label,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onSelect,
    this.footer,
  });

  final String title;
  final String subtitle;
  final List<T> options;
  final String Function(T) label;
  final String? Function(T) description;
  final IconData Function(T) icon;
  final T? selected;
  final ValueChanged<T> onSelect;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      children: [
        Text(title, style: t.headlineMedium),
        const SizedBox(height: 8),
        Text(subtitle, style: t.bodyMedium?.copyWith(color: context.forge.textMuted)),
        const SizedBox(height: 24),
        for (final o in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: selected == o ? AppColors.indigo.withValues(alpha: 0.12) : Theme.of(context).cardTheme.color,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: selected == o ? AppColors.indigo : Theme.of(context).colorScheme.outline,
                  width: selected == o ? 2 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelect(o),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(icon(o), color: selected == o ? AppColors.indigo : context.forge.textMuted),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label(o), style: t.titleSmall),
                            if (description(o) != null) Text(description(o)!, style: t.bodySmall),
                          ],
                        ),
                      ),
                      if (selected == o) const Icon(Icons.check_circle, color: AppColors.indigo),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ?footer,
      ],
    );
  }
}

class _RolePage extends StatelessWidget {
  const _RolePage({required this.level, required this.selected, required this.onSelect});

  final LearnerLevel? level;
  final TargetRole? selected;
  final ValueChanged<TargetRole> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final rec = level == null || selected == null ? null : recommendFor(level!, selected!);
    return _ChoicePage<TargetRole>(
      title: 'What role are you aiming for?',
      subtitle: 'We\'ll highlight the modules and projects that matter most for it.',
      options: TargetRole.values,
      label: (r) => r.label,
      description: (r) => switch (r) {
        TargetRole.automationSpecialist => 'Business workflows with n8n, CRMs and LLM steps.',
        TargetRole.agentEngineer => 'Production agents, RAG, MCP, evals and security.',
        TargetRole.freelancer => 'Sell automation outcomes to clients on retainer.',
      },
      icon: (r) => switch (r) {
        TargetRole.automationSpecialist => Icons.account_tree_outlined,
        TargetRole.agentEngineer => Icons.smart_toy_outlined,
        TargetRole.freelancer => Icons.handshake_outlined,
      },
      selected: selected,
      onSelect: onSelect,
      footer: rec == null
          ? null
          : Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.emerald.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('YOUR PLAN', style: t.labelSmall?.copyWith(color: AppColors.emerald, letterSpacing: 1.1)),
                  const SizedBox(height: 8),
                  Text('First lesson: ${Curriculum.lessonById(rec.startLessonId)!.title}', style: t.titleSmall),
                  const SizedBox(height: 8),
                  for (final line in rec.plan)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 3),
                            child: Icon(Icons.check, size: 16, color: AppColors.emerald),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(line, style: t.bodySmall)),
                        ],
                      ),
                    ),
                  Text(
                    'Projects: ${rec.projectIds.map((id) => projectById(id)!.number).join(', ')}',
                    style: t.labelMedium,
                  ),
                ],
              ),
            ),
    );
  }
}
