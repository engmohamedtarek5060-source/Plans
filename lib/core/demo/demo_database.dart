import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:saudiaaaa/core/demo/demo_backend.dart';
import 'package:saudiaaaa/core/utils/json_parse.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the local company is kept between launches.
abstract interface class DemoStore {
  Future<String?> read();
  Future<void> write(String data);
  Future<void> clear();
}

/// The device's app storage (SharedPreferences: a file on Android, iOS,
/// Windows, macOS and Linux; `localStorage` on the web).
///
/// Not the secure store on purpose: the company is sample business data, not
/// a secret, and Windows' credential store caps an entry at 2.5 KB.
class SharedPreferencesDemoStore implements DemoStore {
  const SharedPreferencesDemoStore();

  static const String _key = 'plans.local_company.v2';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  @override
  Future<void> write(String data) async {
    await (await SharedPreferences.getInstance()).setString(_key, data);
  }

  @override
  Future<void> clear() async {
    await (await SharedPreferences.getInstance()).remove(_key);
  }
}

/// A store that lives as long as the process — for tests.
class MemoryDemoStore implements DemoStore {
  MemoryDemoStore([this.data]);

  String? data;
  int writes = 0;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String data) async {
    this.data = data;
    writes++;
  }

  @override
  Future<void> clear() async => data = null;
}

/// The local mode's database: keeps [DemoBackend]'s company on the device,
/// so accounts, invoices, stock, expenses and everything entered in the app
/// are still there after it is closed.
///
/// [open] loads the saved company (or saves the freshly seeded one), then
/// every write the backend accepts is saved straight away, one write at a
/// time and in order. Nothing is saved before [open]: tests and the
/// `DEMO_MODE=false` build never touch device storage.
class DemoDatabase {
  DemoDatabase({required this.backend, required DemoStore store})
      : _store = store;

  static DemoDatabase? _instance;

  /// The database the app opens in `main` (local mode only).
  static DemoDatabase get instance => _instance ??= DemoDatabase(
        backend: DemoBackend.instance,
        store: const SharedPreferencesDemoStore(),
      );

  final DemoBackend backend;
  final DemoStore _store;

  bool _open = false;
  Future<void> _queue = Future<void>.value();

  bool get isOpen => _open;

  /// Loads the saved company. Returns true when one was restored, false when
  /// the sample company was seeded (first launch, a newer schema, or a
  /// damaged save — which is then replaced).
  Future<bool> open() async {
    var restored = false;
    try {
      final raw = await _store.read();
      if (raw != null && raw.isNotEmpty) {
        restored = backend.restore(asMap(jsonDecode(raw)));
      }
    } catch (e) {
      debugPrint('DemoDatabase: could not read the saved company: $e');
      restored = false;
    }
    _open = true;
    backend.onChanged = _save;
    if (!restored) _save();
    await _queue;
    return restored;
  }

  /// Seeds the sample company again and saves it over the current one.
  Future<void> reset() async {
    backend.reseed();
    if (_open) {
      _save();
      await _queue;
    }
  }

  /// Waits for every pending save.
  Future<void> flush() => _queue;

  /// Takes the snapshot now (so a later write cannot change it) and queues
  /// the save behind the ones already running.
  void _save() {
    if (!_open) return;
    final String data;
    try {
      data = jsonEncode(backend.snapshot());
    } catch (e) {
      debugPrint('DemoDatabase: could not encode the company: $e');
      return;
    }
    _queue = _queue.then((_) async {
      try {
        await _store.write(data);
      } catch (e) {
        debugPrint('DemoDatabase: could not save the company: $e');
      }
    });
  }
}
