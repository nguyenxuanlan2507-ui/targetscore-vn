import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/vi_strings.dart';
import '../../../domain/entities/session_models.dart';
import '../../providers/providers.dart';

/// Trang chủ: danh sách buổi bắn offline + lối vào nhanh Xạ thủ, Mẫu bia, Cài đặt.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.gps_fixed, size: 22),
            SizedBox(width: 8),
            Text(ViStrings.appName),
          ],
        ),
        actions: [
          IconButton(
            tooltip: ViStrings.shooters,
            icon: const Icon(Icons.groups),
            onPressed: () => context.push('/shooters'),
          ),
          IconButton(
            tooltip: ViStrings.targetTemplates,
            icon: const Icon(Icons.track_changes),
            onPressed: () => context.push('/templates'),
          ),
          IconButton(
            tooltip: ViStrings.settings,
            icon: const Icon(Icons.settings),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Row(
              children: [
                Icon(
                  Icons.offline_pin,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    ViStrings.homeSubtitle,
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: sessions.when(
              data: (items) {
                if (items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.crisis_alert,
                            size: 64,
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            ViStrings.noSessionsYet,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _SessionCard(session: items[index]),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Lỗi tải danh sách buổi bắn: $e'),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('fab_new_session'),
        onPressed: () => context.push('/session/new'),
        icon: const Icon(Icons.add),
        label: const Text(ViStrings.newSession),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final ShootingSession session;

  @override
  Widget build(BuildContext context) {
    final dt = session.createdAt;
    final dateStr =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/session/${session.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      session.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (session.weapon != null)
                    _ChipInfo(
                      icon: Icons.gps_fixed,
                      text: session.weapon!.displayName,
                    ),
                  _ChipInfo(
                    icon: Icons.track_changes,
                    text: '${session.courseSlots.length} bia • ${session.shotsPerRound} viên/bia',
                  ),
                  _ChipInfo(
                    icon: Icons.straighten,
                    text: '${session.distanceM.toStringAsFixed(0)} m',
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$dateStr • ${session.rule.labelVi}'
                '${session.weatherNote != null && session.weatherNote!.isNotEmpty ? ' • ${session.weatherNote}' : ''}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipInfo extends StatelessWidget {
  const _ChipInfo({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
