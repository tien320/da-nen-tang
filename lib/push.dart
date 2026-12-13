import 'dart:async';

import 'package:flutter/services.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';

class ExpiryPush {
  static bool get supported =>
      const bool.fromEnvironment('ENABLE_PUSH') &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  ExpiryPush(this.api);
  final Api api;
  final _storage = const FlutterSecureStorage();
  String get _key => 'dicho.push.${api.base}.${api.user['id']}';
  final _subscriptions = <StreamSubscription<dynamic>>[];
  bool _closed = false;

  Future<bool> enabled() async =>
      supported && await _storage.read(key: _key) != null;

  Future<void> connect({
    required void Function(String) onMessage,
    required VoidCallback onOpen,
  }) async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    if (_closed) return;
    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      throw const ApiException(
        'Hãy cho phép thông báo trong cài đặt thiết bị.',
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        await messaging.getAPNSToken() == null) {
      throw const ApiException('Thiết bị chưa nhận mã APNs. Vui lòng thử lại.');
    }
    await _cancelListeners();
    if (_closed) return;
    final first = Completer<void>();
    void failed(Object error) {
      if (!first.isCompleted) {
        first.completeError(error);
      } else if (!_closed) {
        onMessage('Chưa đồng bộ được thiết bị nhận thông báo.');
      }
    }

    final key = _key;
    _subscriptions.add(
      messaging.onRegistered.listen((fid) async {
        try {
          if (_closed) return;
          final old = await _storage.read(key: key);
          if (old != null && old != fid) {
            await api.delete('user/device', {'token': old});
          }
          await api.post('user/device', {'token': fid});
          if (_closed) return;
          await _storage.write(key: key, value: fid);
          if (!first.isCompleted) first.complete();
        } catch (e) {
          failed(e);
        }
      }, onError: failed),
    );
    _subscriptions.add(
      FirebaseMessaging.onMessage.listen((message) {
        final body = message.notification?.body;
        if (!_closed && body != null) onMessage(body);
      }),
    );
    _subscriptions.add(
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        if (!_closed && message.data['screen'] == 'fridge') onOpen();
      }),
    );
    try {
      await Future.wait([
        first.future,
        messaging.register(),
      ], eagerError: true).timeout(const Duration(seconds: 20));
      final initial = await messaging.getInitialMessage();
      if (!_closed && initial?.data['screen'] == 'fridge') onOpen();
    } catch (_) {
      await _cancelListeners();
      rethrow;
    }
  }

  Future<void> openSettings() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      await const MethodChannel('vn.it4788.dicho/notifications')
          .invokeMethod<void>('openSettings');
    }
  }

  Future<void> disable() async {
    if (!supported) return;
    await _cancelListeners();
    final key = _key;
    final token = await _storage.read(key: key);
    if (token != null) {
      try {
        await api.delete('user/device', {'token': token});
      } finally {
        if (Firebase.apps.isNotEmpty) {
          await FirebaseMessaging.instance.unregister();
        }
        await _storage.delete(key: key);
      }
    }
  }

  Future<void> _cancelListeners() async {
    final current = _subscriptions.toList();
    _subscriptions.clear();
    for (final subscription in current) {
      await subscription.cancel();
    }
  }

  void dispose() {
    _closed = true;
    unawaited(_cancelListeners());
  }
}
