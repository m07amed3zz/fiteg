import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'core/db/app_database.dart';
import 'core/db/dao/program_dao.dart';
import 'core/db/dao/settings_dao.dart';
import 'core/models/models.dart';
import 'features/splash/splash_screen.dart';
import 'core/providers.dart';
import 'core/theme/app_theme.dart';

/// Starts the UI first and does the slow work behind a visible screen.
///
/// The previous version awaited the database, the settings and the program
/// seed before calling runApp, so any failure there - or a slow first seed on
/// a low-end phone - left the user on a black screen with nothing to look at
/// and no way back. Now the first frame is always ours, and every step is
/// guarded and logged.
void boot() {
  WidgetsFlutterBinding.ensureInitialized();
  // A build error in release used to paint the default grey box, which reads
  // as a dead app. Show something a person can act on instead.
  ErrorWidget.builder = (details) => Container(
        color: const Color(0xFF0B0A08),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Text(
          'حدث خطأ في هذه الشاشة\n${details.exceptionAsString()}',
          style: const TextStyle(color: Color(0xFFF3ECE2), fontSize: 13),
          textAlign: TextAlign.center,
        ),
      );
  FlutterError.onError = (details) {
    _log('flutter error: ${details.exceptionAsString()}');
    FlutterError.presentError(details);
  };
  runApp(const BootApp());
}

const String _logName = 'startup.log';

Future<void> _log(String message) async {
  // ignore: avoid_print
  print('FitEG startup: $message');
  try {
    final dir = await getDatabasesPath();
    final file = File(p.join(dir, _logName));
    await file.writeAsString(
      '${DateTime.now().toIso8601String()}  $message\n',
      mode: FileMode.append,
      flush: true,
    );
  } catch (_) {
    // Logging must never be the reason startup fails.
  }
}

class BootApp extends StatefulWidget {
  const BootApp({super.key});

  @override
  State<BootApp> createState() => _BootAppState();
}

class _BootAppState extends State<BootApp> {
  AppDatabase? _db;
  AppSettings? _settings;
  Object? _error;
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    unawaited(_boot());
  }

  Future<void> _boot() async {
    setState(() {
      _error = null;
    });
    final started = DateTime.now();
    try {
      final db = await AppDatabase.open();
      final settings = await SettingsDao(db).load();
      // Program seeding is a convenience, never a reason to refuse to start.
      try {
        await ProgramDao(db).ensureStarter();
      } catch (e) {
        await _log('program seed failed, continuing: $e');
      }
      await _log('ready in ${DateTime.now().difference(started).inMilliseconds} ms');
      if (!mounted) return;
      setState(() {
        _db = db;
        _settings = settings;
      });
    } catch (e, s) {
      await _log('startup failed: $e\n$s');
      // A damaged or half-migrated file should not lock him out: open a fresh
      // database next to it and carry on.
      try {
        final dir = await getDatabasesPath();
        final recovery = await AppDatabase.open(path: p.join(dir, 'fiteg-recovery.db'));
        final settings = await SettingsDao(recovery).load();
        await _log('recovered with a fresh database');
        if (!mounted) return;
        setState(() {
          _db = recovery;
          _settings = settings;
          });
        return;
      } catch (e2) {
        await _log('recovery failed: $e2');
      }
      if (!mounted) return;
      setState(() {
        _error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = _db;
    final settings = _settings;
    if (db != null && settings != null && _splashDone) {
      return ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: const FitEgApp(),
      );
    }
    // The launch screen is the first thing painted: it plays its two seconds
    // while the database and the seed do their work behind it, then hands
    // over to the app.
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: SplashScreen(
        error: _error,
        // The bar follows the real work: it fills to the end the moment the
        // database and the settings are in hand, and the screen hands over.
        ready: db != null && settings != null,
        onRetry: _boot,
        onDone: () {
          if (mounted && !_splashDone) setState(() => _splashDone = true);
        },
      ),
    );
  }
}
