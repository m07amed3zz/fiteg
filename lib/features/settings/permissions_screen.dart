import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/health/health_service.dart';
import '../../core/permissions/app_permissions.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../common/app_background.dart';
import '../common/ui.dart';

/// Every permission the app really needs, one row each, with the truth about
/// its state and the system page that grants it.
///
/// The list is what the manifest actually asks for: no camera row, because the
/// app takes pictures through the system camera and the system photo picker,
/// which need no permission of their own.
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

final permissionsSnapshotProvider = FutureProvider<PermissionSnapshot>((ref) => AppPermissions.status());

/// Health Connect's own answer: installed, and are the steps and sleep reads
/// granted. The state lives in Health Connect, not in the app's permission
/// page, so it is read from there.
class HealthAccess {
  const HealthAccess({required this.installed, required this.granted});
  final bool installed;
  final bool granted;
}

final healthAccessProvider = FutureProvider<HealthAccess>((ref) async {
  final HealthService service = ref.watch(healthServiceProvider);
  final bool installed = await service.healthConnectAvailable();
  if (!installed) return const HealthAccess(installed: false, granted: false);
  return HealthAccess(installed: true, granted: await service.hasAccess() ?? false);
});

class _PermissionsScreenState extends ConsumerState<PermissionsScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from a system page is the moment a permission changed: read
    // the real state again instead of trusting what it was when he left.
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(permissionsSnapshotProvider);
      ref.invalidate(healthAccessProvider);
      ref.invalidate(notificationHealthProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool arabic = ref.watch(settingsProvider).locale == 'ar';
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final AsyncValue<PermissionSnapshot> snapshot = ref.watch(permissionsSnapshotProvider);
    final PermissionSnapshot? s = snapshot.asData?.value;
    final HealthAccess? health = ref.watch(healthAccessProvider).asData?.value;
    final bool ready = s?.allReady ?? false;

    Future<void> open(String what) async {
      await AppPermissions.open(what);
      // The page is opening; when he comes back the observer refreshes.
    }

    return AppBackground(
      scene: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(arabic ? 'أذونات التطبيق' : 'App permissions')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.s, Insets.page, 32),
          children: <Widget>[
            AppCard(
              padding: const EdgeInsets.all(Insets.l),
              child: Row(
                children: <Widget>[
                  Icon(
                    ready ? Icons.verified_rounded : Icons.shield_outlined,
                    color: ready ? const Color(0xFF39B26B) : Brand.amber,
                    size: 26,
                  ),
                  const SizedBox(width: Insets.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          ready ? 'كل الأذونات جاهزة' : 'فيه أذونات ناقصة',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: ready ? const Color(0xFF39B26B) : null,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ready
                              ? 'التذكيرات هتوصل في وقتها.'
                              : 'التذكيرات ممكن متشتغلش لحد ما تفعّلها. كل إذن جنبه الزرار اللي بيفتحه.',
                          style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Insets.l),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.s),
              child: Column(
                children: <Widget>[
                  _PermissionRow(
                    icon: Icons.notifications_active_outlined,
                    title: 'الإشعارات',
                    subtitle: 'من غيرها مفيش أي تذكير بيظهر',
                    granted: s?.notifications,
                    onOpen: () => open('notifications'),
                  ),
                  _Divider(),
                  _PermissionRow(
                    icon: Icons.favorite_border_rounded,
                    title: 'الصحة واللياقة البدنية',
                    subtitle: health == null
                        ? 'بنقرا الحالة من Health Connect…'
                        : (!health.installed
                            ? 'Health Connect مش متثبت على الموبايل. ثبّته الأول.'
                            : 'الخطوات والنوم من Health Connect، واختياري. الإذن ده جواه، مش في صفحة أذونات التطبيق.'),
                    granted: health == null ? null : health.granted,
                    openLabel: health != null && !health.installed ? 'ثبّت' : 'فعّل',
                    onOpen: () async {
                      if (health != null && !health.installed) {
                        await ref.read(healthServiceProvider).installHealthConnect();
                      } else {
                        await ref.read(healthServiceProvider).connect();
                      }
                      ref.invalidate(healthAccessProvider);
                    },
                  ),
                  _Divider(),
                  _PermissionRow(
                    icon: Icons.alarm_rounded,
                    title: 'المنبهات والتذكيرات الدقيقة',
                    subtitle: 'تخلي التذكير يوصل في دقيقته بدل ما النظام يجمّعه',
                    granted: s?.exactAlarm,
                    onOpen: () => open('exact'),
                  ),
                  _Divider(),
                  _PermissionRow(
                    icon: Icons.battery_saver_outlined,
                    title: 'البطارية بدون قيود',
                    subtitle: 'HyperOS بتوقف التطبيقات في الخلفية، وده بيقتل التذكيرات',
                    granted: s?.battery,
                    onOpen: () => open('battery'),
                  ),
                  _Divider(),
                  _PermissionRow(
                    icon: Icons.play_circle_outline_rounded,
                    title: 'البدء التلقائي (Autostart)',
                    subtitle: 'مالهاش إذن يقراه التطبيق: افتحها من صفحة التطبيق وفعّلها',
                    granted: null,
                    openLabel: 'صفحة التطبيق',
                    onOpen: () => open('app'),
                  ),
                  _Divider(),
                  _PermissionRow(
                    icon: Icons.directions_walk_rounded,
                    title: 'النشاط البدني',
                    subtitle: 'عدّ الخطوات من حسّاس الحركة، واختياري',
                    granted: s?.activity,
                    onOpen: () => open('activity'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Insets.m),
            AppCard(
              padding: const EdgeInsets.all(Insets.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('أذونات بتتسأل من غير صفحة إذونات', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    'التطبيق بيصوّر بأذون كاميرا النظام وبيقرا الصور من منتقي النظام، فمش محتاج إذن كاميرا أو ملفات. مفيش إذن زيادة بنطلبه من غير لازمة.',
                    style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Insets.m),
            TextButton.icon(
              onPressed: () {
                ref.invalidate(permissionsSnapshotProvider);
                ref.invalidate(notificationHealthProvider);
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('تحديث الحالة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Divider(
        height: 1,
        indent: 64,
        color: Theme.of(context).colorScheme.outlineVariant,
      );
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onOpen,
    this.openLabel = 'فعّل',
  });

  final IconData icon;
  final String title;
  final String subtitle;

  /// null when the system does not expose this state (autostart).
  final bool? granted;
  final VoidCallback onOpen;
  final String openLabel;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool? on = granted;
    final Color tone = on == null
        ? scheme.onSurfaceVariant
        : (on ? const Color(0xFF39B26B) : const Color(0xFFFFB020));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconBadge(icon: icon, size: 38),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
                    const SizedBox(width: 6),
                    if (on != null)
                      Row(
                        children: <Widget>[
                          Icon(on ? Icons.check_circle_rounded : Icons.cancel_outlined, size: 15, color: tone),
                          const SizedBox(width: 3),
                          Text(
                            on ? 'مفعّل' : 'ناقص',
                            style: theme.textTheme.labelSmall?.copyWith(color: tone, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(width: Insets.s),
          TextButton(
            onPressed: onOpen,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(openLabel),
          ),
        ],
      ),
    );
  }
}
