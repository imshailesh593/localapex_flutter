// Measures how smoothly the real screens run on a real phone.
//
//   flutter build ios --release -t benchmark/frame_benchmark.dart \
//     --dart-define=BASE_URL=http://127.0.0.1:8099/api/v1
//   xcrun devicectl device install app --device <id> build/ios/iphoneos/Runner.app
//   xcrun devicectl device process launch --device <id> in.mavericinfotech.localapex
//
// It runs the app's own screens against a small server inside the app that
// answers with made-up data, and replaces the phone's saved settings with
// in-memory ones. It never reads or changes the signed-in account and never
// contacts the live API. Results print as lines starting with BENCH.
//
// Not part of the app: nothing under lib/ imports this file.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:localapex_app/app_nav.dart';
import 'package:localapex_app/providers/app_provider.dart';
import 'package:localapex_app/providers/auth_provider.dart';
import 'package:localapex_app/screens/home_screen.dart';
import 'package:localapex_app/screens/insights_screen.dart';
import 'package:localapex_app/screens/qa_screen.dart';
import 'package:localapex_app/services/tour_service.dart';
import 'package:localapex_app/theme/app_theme.dart';
import 'package:localapex_app/theme/theme_controller.dart';

import 'fake_data.dart';

const _baseUrl = String.fromEnvironment('BASE_URL');
const _port = 8099;

/// A signed-in Growth account, without touching Firebase or the store.
class _BenchAuth extends AuthProvider {
  @override
  bool get loading => false;
  @override
  bool get isLoggedIn => true;
  @override
  String get userName => 'Bench User';
  @override
  String get planType => 'growth';
  @override
  String get tenantName => 'Bench Clinic';
  @override
  DateTime? get planValidUntil => DateTime.now().add(const Duration(days: 200));
}

final _navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!_baseUrl.startsWith('http://127.0.0.1')) {
    // Refuse to run against the live API.
    runApp(const MaterialApp(home: Center(child: Text('Set BASE_URL to the local server'))));
    return;
  }
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  await TourService.markSeen();
  // ignore: invalid_use_of_visible_for_testing_member
  FlutterSecureStorage.setMockInitialValues({'token': 'bench'});

  final old = File('${(await getApplicationDocumentsDirectory()).path}/bench.txt');
  if (old.existsSync()) old.deleteSync();

  final png = await _samplePng();
  await _serve(png);

  final app = AppProvider();
  final recorder = _Recorder();
  SchedulerBinding.instance.addTimingsCallback(recorder.add);

  recorder.start('startup + dashboard load');
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(create: (_) => _BenchAuth()),
        ChangeNotifierProvider.value(value: app),
        ChangeNotifierProvider(create: (_) => ThemeController()),
      ],
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        theme: AppTheme.theme,
        home: HomeScreen(key: homeScreenKey),
      ),
    ),
  );
  unawaited(_run(recorder));
}

Future<void> _run(_Recorder rec) async {
  await _pause(3500);
  await rec.stop();

  await rec.measure('dashboard scroll', _scrollUpAndDown);
  await rec.measure('tab switching', () async {
    for (final i in [1, 2, 3, 0, 1, 0, 2, 0]) {
      homeScreenKey.currentState!.switchTab(i);
      await _pause(350);
    }
  });
  homeScreenKey.currentState!.switchTab(1);
  await _pause(1200);
  await rec.measure('reviews scroll', _scrollUpAndDown);
  homeScreenKey.currentState!.switchTab(0);
  await _pause(500);

  await rec.measure('create open', () async {
    homeScreenKey.currentState!.switchTab(3);
    await _pause(1500);
  });
  await rec.measure('create scroll', _scrollUpAndDown);
  homeScreenKey.currentState!.switchTab(0);
  await _pause(500);

  await _page(rec, 'questions', const QaScreen());
  await _page(rec, 'insights', const InsightsScreen());

  await _report('BENCH done');
}

Future<void> _page(_Recorder rec, String name, Widget screen) async {
  await rec.measure('$name open', () async {
    unawaited(_navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen)));
    await _pause(1500);
  });
  await rec.measure('$name scroll', _scrollUpAndDown);
  await rec.measure('$name close', () async {
    _navigatorKey.currentState!.pop();
    await _pause(700);
  });
}

Future<void> _pause(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

/// Four quick flicks down, four back up, like a thumb would.
Future<void> _scrollUpAndDown() async {
  for (var i = 0; i < 8; i++) {
    await _flick(up: i < 4);
    await _pause(550);
  }
}

/// Prints a line and keeps it in Documents/bench.txt, to copy off the phone.
Future<void> _report(String line) async {
  debugPrint(line);
  final dir = await getApplicationDocumentsDirectory();
  await File('${dir.path}/bench.txt').writeAsString('$line\n', mode: FileMode.append, flush: true);
}

int _pointer = 900;

Future<void> _flick({required bool up}) async {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final size = view.physicalSize / view.devicePixelRatio;
  final x = size.width * .5;
  var y = size.height * (up ? .70 : .35);
  final step = up ? -14.0 : 14.0;
  final id = _pointer++;
  final clock = Stopwatch()..start();
  final gestures = GestureBinding.instance;
  gestures.handlePointerEvent(PointerDownEvent(pointer: id, position: Offset(x, y), timeStamp: clock.elapsed));
  for (var i = 0; i < 14; i++) {
    await _pause(8);
    y += step;
    gestures.handlePointerEvent(
      PointerMoveEvent(pointer: id, position: Offset(x, y), delta: Offset(0, step), timeStamp: clock.elapsed),
    );
  }
  gestures.handlePointerEvent(PointerUpEvent(pointer: id, position: Offset(x, y), timeStamp: clock.elapsed));
}

/// Collects frame timings for one scenario at a time.
class _Recorder {
  final List<ui.FrameTiming> _frames = [];
  String? _name;

  void add(List<ui.FrameTiming> timings) {
    if (_name != null) _frames.addAll(timings);
  }

  void start(String name) {
    _frames.clear();
    _name = name;
  }

  Future<void> measure(String name, Future<void> Function() body) async {
    await _pause(1100); // let the previous scenario's timings arrive
    start(name);
    await body();
    await stop();
  }

  Future<void> stop() async {
    await _pause(1100); // timings are reported about once a second
    final name = _name!;
    _name = null;
    final hz = WidgetsBinding.instance.platformDispatcher.displays.first.refreshRate;
    final budget = 1000 / hz;
    double ms(Duration d) => d.inMicroseconds / 1000;
    final build = _frames.map((f) => ms(f.buildDuration)).toList()..sort();
    final raster = _frames.map((f) => ms(f.rasterDuration)).toList()..sort();
    if (build.isEmpty) return;
    double p(List<double> v, double q) => v[((v.length - 1) * q).round()];
    final late = _frames.where((f) => ms(f.buildDuration) > budget || ms(f.rasterDuration) > budget).length;
    // Time between consecutive frames while something was moving.
    final starts = _frames.map((f) => f.timestampInMicroseconds(ui.FramePhase.vsyncStart) / 1000).toList()..sort();
    final gaps = [for (var i = 1; i < starts.length; i++) starts[i] - starts[i - 1]]..removeWhere((g) => g > 60);
    final gap = gaps.isEmpty ? 0.0 : gaps.reduce((a, b) => a + b) / gaps.length;
    String f(double v) => v.toStringAsFixed(1);
    await _report(
      'BENCH ${name.padRight(26)} screen=${hz.round()}Hz fps=${gap == 0 ? '-' : (1000 / gap).round()} '
      'frames=${_frames.length} late=$late (${f(late * 100 / _frames.length)}%) '
      'build p50/p99/max=${f(p(build, .5))}/${f(p(build, .99))}/${f(build.last)} '
      'raster p50/p99/max=${f(p(raster, .5))}/${f(p(raster, .99))}/${f(raster.last)}',
    );
  }
}

// ── Made-up data ────────────────────────────────────────────────────────────

/// A 1024px square, the size the real AI graphics come in.
Future<Uint8List> _samplePng() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 1024, 1024),
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, const Offset(1024, 1024), const [
        Color(0xFFC0392B),
        Color(0xFFF2A71B),
      ]),
  );
  for (var i = 0; i < 400; i++) {
    canvas.drawCircle(
      Offset((i * 137) % 1024, (i * 271) % 1024),
      6.0 + i % 40,
      Paint()..color = Color.fromARGB(90, (i * 31) % 255, (i * 67) % 255, (i * 13) % 255),
    );
  }
  final image = await recorder.endRecording().toImage(1024, 1024);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<void> _serve(Uint8List png) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, _port);
  var signature = 0;
  server.listen((request) async {
    final path = request.uri.path.replaceFirst('/api/v1', '');
    final response = request.response;
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (path.startsWith('/image/')) {
      response.headers.contentType = ContentType('image', 'png');
      response.add(png);
      await response.close();
      return;
    }
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(fakeAnswer(path, 'http://127.0.0.1:$_port/api/v1/image', ++signature, days: int.tryParse(request.uri.queryParameters['days'] ?? '') ?? 30)));
    await response.close();
  });
}
