import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants/vi_strings.dart';
import 'presentation/screens/capture/corner_adjust_screen.dart';
import 'presentation/screens/capture/guided_capture_screen.dart';
import 'presentation/screens/home/home_screen.dart';
import 'presentation/screens/review/result_review_screen.dart';
import 'presentation/screens/session/create_session_screen.dart';
import 'presentation/screens/session/session_detail_screen.dart';
import 'presentation/screens/settings/settings_screen.dart';
import 'presentation/screens/shooters/shooters_screen.dart';
import 'presentation/screens/templates/templates_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/session/new',
        builder: (context, state) => const CreateSessionScreen(),
      ),
      GoRoute(
        path: '/session/:sessionId',
        builder: (context, state) {
          final id = int.parse(state.pathParameters['sessionId']!);
          return SessionDetailScreen(sessionId: id);
        },
      ),
      GoRoute(
        path: '/session/:sessionId/capture/:roundId',
        builder: (context, state) {
          final sid = int.parse(state.pathParameters['sessionId']!);
          final rid = int.parse(state.pathParameters['roundId']!);
          return GuidedCaptureScreen(sessionId: sid, roundId: rid);
        },
      ),
      GoRoute(
        path: '/round/:roundId/corners',
        builder: (context, state) {
          final rid = int.parse(state.pathParameters['roundId']!);
          return CornerAdjustScreen(roundId: rid);
        },
      ),
      GoRoute(
        path: '/round/:roundId/review',
        builder: (context, state) {
          final rid = int.parse(state.pathParameters['roundId']!);
          return ResultReviewScreen(roundId: rid);
        },
      ),
      GoRoute(
        path: '/shooters',
        builder: (context, state) => const ShootersScreen(),
      ),
      GoRoute(
        path: '/templates',
        builder: (context, state) => const TemplatesScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});

class TargetScoreApp extends ConsumerWidget {
  const TargetScoreApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: ViStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3F5B2E),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
