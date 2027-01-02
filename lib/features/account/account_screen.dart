import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_messages.dart';
import '../../core/auth/google_auth.dart';
import '../../core/sync/sync_controller.dart';
import '../../core/db/dao/profile_dao.dart';
import '../../core/format/ar_num.dart';
import '../../core/profile/avatar.dart';
import '../../core/providers.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../common/ui.dart';
import '../progress/history_screen.dart';
import '../settings/settings_screen.dart';
import 'credits_screen.dart';
import 'profile_sheet.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../common/motion.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final settings = ref.watch(settingsProvider);
    final profile = ref.watch(profileProvider).asData?.value ?? const Profile();
    final targets = ref.watch(targetsProvider).asData?.value ?? Targets.fallback;
    final controller = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Insets.page, Insets.m, Insets.page, 32),
          children: [
            const MicroLabel('FitEG'),
            const SizedBox(height: 4),
            Text(l.tabAccount, style: text.displaySmall),
            const SizedBox(height: 10),
            Text(l.accountSubtitle, style: text.bodySmall),
            const SizedBox(height: Insets.l),
            GestureDetector(
              onTap: () => showProfileSheet(context, ref, profile),
              child: AppCard(
                gradient: Brand.amberGradient,
                child: Row(
                  children: [
                    // His picture: the one he chose, else the mark. Tapping it
                    // changes or removes it.
                    GestureDetector(
                      onTap: () => showAvatarSheet(context, ref),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: <Widget>[
                          const ProfileAvatar(size: 56),
                          PositionedDirectional(
                            end: -2,
                            bottom: -2,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(color: Brand.ink, shape: BoxShape.circle),
                              child: const Icon(Icons.photo_camera_rounded, size: 11, color: Brand.cream),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Insets.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  settings.displayName.isEmpty ? l.profile : settings.displayName,
                                  style: text.titleMedium?.copyWith(color: Brand.ink),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.edit_rounded, color: Brand.inkSoft, size: 15),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            // Nothing of his yet: say so instead of printing
                            // the numbers the questions open with, which read
                            // as if he had chosen them.
                            profileWasSet(profile)
                                ? [
                                    if (profile.weightKg != null) '${numText(profile.weightKg!, decimals: 1)} كجم',
                                    if (profile.heightCm != null) '${numText(profile.heightCm!)} سم',
                                    // The age comes from the birth date the
                                    // questions produced, so all three answers
                                    // are visible here.
                                    if (profile.age != null) '${numText(profile.age!)} سنة',
                                    'هدف ${numText(targets.kcal)} سعرة',
                                  ].join(' · ')
                                : (settings.locale == 'ar'
                                    ? 'لسه محددتش طولك ووزنك — اضغط هنا'
                                    : 'Your height and weight are not set — tap here'),
                            style: text.labelSmall?.copyWith(color: Brand.inkSoft, letterSpacing: 0),
                          ),
                        ],
                      ),
                    ),
                    // forward points left in Arabic, so the glyph is not mirrored
                    const Directionality(
                      textDirection: TextDirection.ltr,
                      child: Icon(Icons.chevron_left_rounded, color: Brand.inkSoft, size: 20),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Insets.m),
            // The log: every day behind the counters, and every change to the
            // facts that do not reset.
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.s),
              child: _row(
                context,
                icon: Icons.history_rounded,
                title: 'السجل',
                subtitle: 'كل يوم: ميه، وجبات، سعرات، تمرين، وتغييرات بياناتك',
                trailing: const Icon(Icons.chevron_left_rounded, size: 20),
                onTap: () => Navigator.of(context).push(sharedAxisRoute(const HistoryScreen())),
              ),
            ),
            const SizedBox(height: Insets.m),
            const _GoogleAccountCard(),
            const SizedBox(height: Insets.xl),
            // Settings live on their own screen; this is only the way in.
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.s),
              child: _row(
                context,
                icon: Icons.tune_rounded,
                title: l.settings,
                subtitle: settings.locale == 'ar' ? 'اللغة، الثيم، الوحدات، الإشعارات' : 'Language, theme, units, alerts',
                trailing: const Icon(Icons.chevron_left_rounded, size: 20),
                onTap: () => Navigator.of(context).push(sharedAxisRoute(const SettingsScreen())),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, {required IconData icon, required String title, String? subtitle, Widget? trailing, VoidCallback? onTap, bool latinSubtitle = false}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.l, vertical: Insets.m),
      child: Row(
        children: [
          IconBadge(icon: icon, size: 38),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                if (subtitle != null)
                  // A line made of Latin runs is its own LTR paragraph; inside
                  // an RTL paragraph the runs would come out in reverse order.
                  latinSubtitle
                      ? Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                        )
                      : Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
      ),
    );
  }
}

/// Google sign-in through Android Credential Manager: the system sheet lists
/// the accounts on the device, with no browser round trip.
class _GoogleAccountCard extends ConsumerStatefulWidget {
  const _GoogleAccountCard();

  @override
  ConsumerState<_GoogleAccountCard> createState() => _GoogleAccountCardState();
}

class _GoogleAccountCardState extends ConsumerState<_GoogleAccountCard> {
  bool _busy = false;
  GoogleAccount? _account;

  Future<void> _signIn() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final account = await GoogleAuth.signIn();
      if (!mounted) return;
      setState(() => _account = account);
      // Signing in is only useful if the days get backed up, so do both here.
      final ok = await ref.read(syncControllerProvider.notifier).startWithToken(account.idToken);
      if (!mounted) return;
      final sync = ref.read(syncControllerProvider);
      // The account and this phone disagree about the fixed facts: ask now,
      // while he is looking, instead of leaving it buried on this screen.
      if (ok && sync.choice != null && mounted) {
        await _askWhichProfile(sync.choice!);
        if (!mounted) return;
      }
      messenger.showSnackBar(SnackBar(
        content: Text(ok
            ? (sync.message ?? 'تم تسجيل الدخول: ${account.email}')
            : (sync.message ?? 'تم الدخول بجوجل، بس النسخ الاحتياطي ما اتظبطش.')),
      ));
    } on GoogleAuthUnavailable catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(e.reason == 'client_id_missing'
            ? 'تسجيل الدخول بجوجل جاهز، وينقصه معرّف عميل (client ID) من Google Cloud.'
            : 'تسجيل الدخول بجوجل متاح على أندرويد فقط.'),
      ));
    } on GoogleAuthFailure catch (e) {
      final message = signInFailureMessage(e, arabic: true);
      if (message != null) {
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _askWhichProfile(Map<String, Object?> choice) async {
    final bool? useCloud = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('بياناتك مختلفة بين حسابك والجهاز'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('حسابك عليه بيانات، والجهاز عليه بيانات تانية. اختار اللي نكمّل بيه:'),
            const SizedBox(height: 12),
            _SideLine(label: 'من حسابك', text: _ProfileChoiceCard.facts(choice['cloud'])),
            const SizedBox(height: 6),
            _SideLine(label: 'على الجهاز', text: _ProfileChoiceCard.facts(choice['local'])),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('بيانات الجهاز'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('بيانات حسابي'),
          ),
        ],
      ),
    );
    if (useCloud == null) return;
    await ref.read(syncControllerProvider.notifier).resolveProfileChoice(useCloud: useCloud);
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تسجيل الخروج؟'),
        content: const Text('سجلك على الجهاز هيفضل زي ما هو. اللي هيقف هو النسخ الاحتياطي للسحابة لحد ما تسجّل الدخول تاني.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('خروج')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(syncControllerProvider.notifier).signOut();
    await ref.read(settingsDaoProvider).save('signed_in', '0');
    ref.invalidate(signedInProvider);
    if (!mounted) return;
    setState(() => _account = null);
  }

  /// One plain sentence about the backup, no icons or codes to decode.
  String _syncLine(SyncStatus sync) {
    if (sync.busy) return 'بيتم النسخ الاحتياطي دلوقتي…';
    final at = sync.lastSync;
    if (at == null) return 'مفيش نسخة احتياطية لسه.';
    final d = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'آخر نسخة: ${d.year}/${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}'
        ' — ${sync.days} يوم محفوظ';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final sync = ref.watch(syncControllerProvider);
    // Signed in is the account's state, not this widget's: the session is read
    // back from storage on start, so the card still names him after a restart.
    final signed = sync.signedIn || _account != null;
    final String signedName = _account != null
        ? _account!.displayName.ifEmpty(_account!.email)
        : (sync.email ?? '');
    return AppCard(
      padding: const EdgeInsets.all(Insets.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          IconBadge(icon: LucideIcons.mail, color: scheme.primary),
          const SizedBox(width: Insets.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(signed ? signedName : 'حساب جوجل', style: text.titleSmall),
                const SizedBox(height: 2),
                Text(
                  signed
                      ? 'متصل بحسابك، وسجلك بيتحفظ في السحابة'
                      : 'سجّل الدخول بحساب جوجل الموجود على جهازك، ليُحفظ سجلك في حسابك ويُستعاد على أي جهاز آخر.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                if (signed) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    _syncLine(sync),
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
                if (signed && sync.choice != null) ...<Widget>[
                  const SizedBox(height: Insets.m),
                  _ProfileChoiceCard(choice: sync.choice!, busy: sync.busy),
                ],
              ],
            ),
          ),
            ],
          ),
          const SizedBox(height: Insets.m),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _busy
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : signed
                    ? Row(children: <Widget>[
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: sync.busy
                              ? null
                              : () => ref.read(syncControllerProvider.notifier).syncNow(),
                          child: const Text('مزامنة الآن'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: sync.busy
                              ? null
                              : () => ref.read(syncControllerProvider.notifier).restoreNow(),
                          child: const Text('استعادة'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: _signOut,
                          child: const Text('خروج'),
                        ),
                      ])
                    : PressScale(child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: _signIn,
                        child: const Text('دخول'),
                      )),
          ),
        ],
      ),
    );
  }
}


extension _IfEmpty on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}


/// The account's fixed facts beside this phone's, with the two ways out.
class _ProfileChoiceCard extends ConsumerWidget {
  const _ProfileChoiceCard({required this.choice, required this.busy});

  final Map<String, Object?> choice;
  final bool busy;

  static String facts(Object? side) {
    if (side is! Map) return 'مفيش بيانات';
    final List<String> parts = <String>[];
    final num? height = side['height_cm'] as num?;
    final num? weight = side['weight_kg'] as num?;
    final num? target = side['target_weight_kg'] as num?;
    final String? birth = side['birth_date'] as String?;
    if (height != null) parts.add('الطول ${numText(height.toDouble())} سم');
    if (weight != null) parts.add('الوزن ${numText(weight.toDouble(), decimals: 1)} كجم');
    final int? age = _ageFrom(birth);
    if (age != null) parts.add('العمر $age سنة');
    if (target != null) parts.add('الهدف ${numText(target.toDouble(), decimals: 1)} كجم');
    switch (side['goal'] as String?) {
      case 'bulk':
        parts.add('تضخيم');
      case 'cut':
        parts.add('تنشيف');
      case 'maintain':
        parts.add('ثبات');
    }
    return parts.isEmpty ? 'مفيش بيانات' : parts.join('، ');
  }

  static int? _ageFrom(String? birth) {
    if (birth == null) return null;
    final DateTime? date = DateTime.tryParse(birth);
    if (date == null) return null;
    final DateTime now = DateTime.now();
    int years = now.year - date.year;
    if (now.month < date.month || (now.month == date.month && now.day < date.day)) years--;
    return years;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(Insets.m),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(Radii.field),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('بياناتك مختلفة بين حسابك والجهاز', style: text.titleSmall),
          const SizedBox(height: 6),
          _SideLine(label: 'من حسابك', text: facts(choice['cloud'])),
          const SizedBox(height: 4),
          _SideLine(label: 'على الجهاز', text: facts(choice['local'])),
          const SizedBox(height: Insets.s),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton(
                  onPressed: busy ? null : () => ref.read(syncControllerProvider.notifier).resolveProfileChoice(useCloud: true),
                  child: const Text('بيانات حسابي'),
                ),
              ),
              const SizedBox(width: Insets.s),
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => ref.read(syncControllerProvider.notifier).resolveProfileChoice(useCloud: false),
                  child: const Text('بيانات الجهاز'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SideLine extends StatelessWidget {
  const _SideLine({required this.label, required this.text});
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final TextStyle? style = Theme.of(context).textTheme.bodySmall;
    final Color color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(text: '$label: ', style: style?.copyWith(color: color, fontWeight: FontWeight.w700)),
          TextSpan(text: text, style: style?.copyWith(color: color)),
        ],
      ),
    );
  }
}


/// The picture's own sheet: change it from the camera or the gallery, or take
/// it off. What he picks is stored with his settings and travels to his
/// account, so a new phone shows the same face.
Future<void> showAvatarSheet(BuildContext context, WidgetRef ref) async {
  final AvatarInfo? info = ref.read(avatarProvider).asData?.value;
  final String? action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(height: 4),
          ListTile(
            leading: const Icon(Icons.photo_camera_rounded),
            title: const Text('تغيير الصورة بالكاميرا'),
            onTap: () => Navigator.of(context).pop('camera'),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded),
            title: const Text('تغيير الصورة من الاستوديو'),
            onTap: () => Navigator.of(context).pop('gallery'),
          ),
          if (info?.hasCustom ?? false)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE05B4A)),
              title: const Text('إزالة الصورة', style: TextStyle(color: Color(0xFFE05B4A))),
              onTap: () => Navigator.of(context).pop('remove'),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (action == null) return;
  final AvatarService service = ref.read(avatarServiceProvider);
  if (action == 'remove') {
    await service.remove();
    return;
  }
  try {
    final XFile? picked = await ImagePicker().pickImage(
      source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 90,
    );
    if (picked == null) return;
    await service.savePicked(await picked.readAsBytes());
    // The picture belongs to the account, not to this phone: send it up now.
    await ref.read(syncControllerProvider.notifier).syncNow();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر فتح الصور على الموبايل.')));
    }
  }
}
