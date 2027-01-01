import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/vi_strings.dart';
import '../../../data/export/word_export_service.dart';
import '../../../domain/entities/military_catalog.dart';
import '../../../domain/entities/session_models.dart';
import '../../providers/providers.dart';
import '../../theme/app_theme.dart';

/// Trang chủ thiết kế chiến thuật mang dấu ấn Trung đoàn 3 — Đoàn Hoa Lư:
///  * Banner huy hiệu Trung đoàn 3 + thống kê nhanh (buổi bắn, xạ thủ, ngoại tuyến).
///  * Lối vào nhanh Xạ thủ, Mẫu bia, Cài đặt.
///  * Danh sách buổi bắn phân màu theo từng loại súng (`STV-380`, `K54`, `TRL`).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(sessionsProvider);
    final shootersAsync = ref.watch(shootersProvider);
    final sessionCount = sessionsAsync.value?.length ?? 0;
    final shooterCount = shootersAsync.value?.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const TrungDoanLogo(size: 32, showGoldRing: false),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                ViStrings.appName,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 6),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.oliveDeep.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppTheme.olivePrimary.withValues(alpha: 0.6),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 8, color: Color(0xFF69F0AE)),
                SizedBox(width: 5),
                Text(
                  'OFFLINE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: Color(0xFFD7F5D4),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: ViStrings.shooters,
            icon: const Icon(Icons.groups_outlined),
            onPressed: () => context.push('/shooters'),
          ),
          IconButton(
            tooltip: ViStrings.targetTemplates,
            icon: const Icon(Icons.track_changes),
            onPressed: () => context.push('/templates'),
          ),
          IconButton(
            tooltip: ViStrings.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
        children: [
          // 1. Hero Banner Huy hiệu Trung đoàn 3 — Đoàn Hoa Lư.
          _UnitHeroBanner(
            sessionCount: sessionCount,
            shooterCount: shooterCount,
          ),
          const SizedBox(height: 14),

          // 2. Thanh truy cập nhanh chức năng chính.
          Row(
            children: [
              Expanded(
                child: _QuickNavCard(
                  icon: Icons.groups,
                  accent: AppTheme.heritageGold,
                  title: ViStrings.shooters,
                  subtitle: '$shooterCount hồ sơ',
                  onTap: () => context.push('/shooters'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickNavCard(
                  icon: Icons.track_changes,
                  accent: AppTheme.olivePrimary,
                  title: ViStrings.targetTemplates,
                  subtitle: 'Cấu hình JSON',
                  onTap: () => context.push('/templates'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickNavCard(
                  icon: Icons.tune,
                  accent: AppTheme.skyAccent,
                  title: ViStrings.settings,
                  subtitle: 'AI / OpenCV',
                  onTap: () => context.push('/settings'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 3. Tiêu đề danh sách buổi bắn.
          Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: AppTheme.heritageGold,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'DANH SÁCH BUỔI BẮN',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: AppTheme.heritageGold,
                  ),
                ),
              ),
              Text(
                '$sessionCount buổi',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 4. Danh sách buổi bắn.
          sessionsAsync.when(
            data: (items) {
              if (items.isEmpty) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.borderSubtle),
                  ),
                  child: Column(
                    children: [
                      const Opacity(
                        opacity: 0.9,
                        child: TrungDoanLogo(size: 76),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        ViStrings.noSessionsYet,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => context.push('/session/new'),
                        icon: const Icon(Icons.add_circle_outline),
                        label: const Text('Bắt đầu buổi bắn đầu tiên'),
                      ),
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  for (final s in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _SessionCard(session: s),
                    ),
                ],
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Lỗi tải danh sách buổi bắn: $e'),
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

class _UnitHeroBanner extends StatelessWidget {
  const _UnitHeroBanner({
    required this.sessionCount,
    required this.shooterCount,
  });

  final int sessionCount;
  final int shooterCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A3320),
            Color(0xFF15241A),
            Color(0xFF1F1B12),
          ],
        ),
        border: Border.all(
          color: AppTheme.heritageGold.withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                const TrungDoanLogo(size: 72),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.heritageCrimson.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color:
                                AppTheme.heritageCrimson.withValues(alpha: 0.7),
                          ),
                        ),
                        child: const Text(
                          ViStrings.unitBannerTitle,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppTheme.heritageGold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Chấm Điểm Bia Bắn Thông Minh',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'STV-380 • K54 (Bia 4b, 4c) • TRL • Xuất mẫu Word chuẩn',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.26),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.borderSubtle.withValues(alpha: 0.8),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _StatPill(
                      label: 'Buổi bắn',
                      value: '$sessionCount',
                      color: AppTheme.olivePrimary,
                    ),
                  ),
                  Container(width: 1, height: 24, color: AppTheme.borderSubtle),
                  Expanded(
                    child: _StatPill(
                      label: 'Xạ thủ',
                      value: '$shooterCount',
                      color: AppTheme.heritageGold,
                    ),
                  ),
                  Container(width: 1, height: 24, color: AppTheme.borderSubtle),
                  const Expanded(
                    child: _StatPill(
                      label: 'Chế độ',
                      value: 'Offline',
                      color: Color(0xFF69F0AE),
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
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
      ],
    );
  }
}

class _QuickNavCard extends StatelessWidget {
  const _QuickNavCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceCard,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: accent),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                  color: AppTheme.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final ShootingSession session;

  Color _weaponAccent(WeaponType? w) {
    switch (w) {
      case WeaponType.k54:
        return AppTheme.heritageGold;
      case WeaponType.trl:
        return const Color(0xFFFF7A59);
      case WeaponType.stv380:
      case null:
        return AppTheme.olivePrimary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dt = session.createdAt;
    final dateStr =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    final accent = _weaponAccent(session.weapon);
    final wordSpec = WordTemplateSpec.forSession(session);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/session/${session.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: accent.withValues(alpha: 0.5)),
                    ),
                    child: Icon(
                      session.weapon == WeaponType.k54
                          ? Icons.my_location
                          : session.weapon == WeaponType.trl
                              ? Icons.bolt
                              : Icons.gps_fixed,
                      color: accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.name,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$dateStr • ${session.rule.labelVi}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: AppTheme.heritageGold,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (session.weapon != null)
                    _BadgePill(
                      icon: Icons.military_tech,
                      text: session.weapon!.displayName,
                      accent: accent,
                    ),
                  _BadgePill(
                    icon: Icons.track_changes,
                    text:
                        '${session.courseSlots.length} bia • ${session.shotsPerRound} viên/bia',
                    accent: AppTheme.textMuted,
                  ),
                  _BadgePill(
                    icon: Icons.straighten,
                    text: '${session.distanceM.toStringAsFixed(0)} m',
                    accent: AppTheme.textMuted,
                  ),
                  _BadgePill(
                    icon: Icons.description_outlined,
                    text: wordSpec.displayName,
                    accent: AppTheme.skyAccent,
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

class _BadgePill extends StatelessWidget {
  const _BadgePill({
    required this.icon,
    required this.text,
    required this.accent,
  });

  final IconData icon;
  final String text;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: accent),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: accent == AppTheme.textMuted
                  ? AppTheme.textPrimary
                  : accent,
            ),
          ),
        ],
      ),
    );
  }
}
