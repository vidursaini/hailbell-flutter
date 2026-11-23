// The web plugin against a fake `window.Hailbell`, in a real browser:
//   flutter test --platform chrome test/hailbell_web_test.dart
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:hailbell/hailbell.dart';
import 'package:hailbell/src/hailbell_web.dart';

/// A stand-in for the web widget: records each call and keeps its listeners.
class FakeWidget {
  final List<String> calls = [];
  final Map<String, JSFunction> listeners = {};
  JSAny? lastIdentify;
  bool failDelete = false;

  JSObject build() {
    final o = JSObject();
    o['version'] = '2'.toJS;
    o['unread'] = 3.toJS;
    o['open'] = (() => calls.add('open')).toJS;
    o['setTheme'] = ((JSString t) => calls.add('setTheme ${t.toDart}')).toJS;
    o['identify'] = ((JSAny next) {
      lastIdentify = next;
      calls.add('identify');
      return Future<JSAny?>.value().toJS;
    }).toJS;
    o['track'] = ((JSString name, JSAny props) {
      calls.add('track ${name.toDart} ${(props.dartify()! as Map)['source']}');
      return Future<JSAny?>.value().toJS;
    }).toJS;
    o['reset'] = (() {
      calls.add('reset');
      return Future<JSAny?>.value().toJS;
    }).toJS;
    o['deleteData'] = (() {
      calls.add('deleteData');
      return (failDelete ? Future<JSAny?>.error('offline') : Future<JSAny?>.value()).toJS;
    }).toJS;
    o['on'] = ((JSString name, JSFunction fn) {
      listeners[name.toDart] = fn;
      return o;
    }).toJS;
    return o;
  }

  void emit(String name, JSAny? value) => listeners[name]!.callAsFunction(null, value);
}

Map<Object?, Object?> identifyArgs(FakeWidget w) => w.lastIdentify.dartify()! as Map<Object?, Object?>;

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeWidget fake;

  setUpAll(() {
    HailbellWeb.registerWith(webPluginRegistrar);
    webPluginRegistrar.registerMessageHandler();
    fake = FakeWidget();
    globalContext['Hailbell'] = fake.build();
  });

  test('calls before configure wait, then reach the widget the page already has', () async {
    Hailbell.darkMode = true;
    await Hailbell.setMetadata({'plan': 'free'});
    await Hailbell.identify(userId: 'u1', name: 'Ada');
    expect(fake.calls, isEmpty);

    await Hailbell.configure(appId: 'app_web');
    await settle();
    expect(fake.calls, ['setTheme dark', 'identify']);
    expect(identifyArgs(fake), {
      'metadata': {'plan': 'free'},
      'userId': 'u1',
      'name': 'Ada',
    });
    expect(Hailbell.unreadCount.value, 3);
  });

  test('open, track, metadata, theme and reset go to the widget', () async {
    fake.calls.clear();
    await Hailbell.track('chat_opened', properties: {'source': 'settings'});
    await Hailbell.open();
    await Hailbell.setMetadata({'plan': 'pro'});
    expect(identifyArgs(fake), {
      'metadata': {'plan': 'pro'}
    });
    Hailbell.darkMode = null;
    await settle();
    await Hailbell.reset();
    expect(fake.calls, ['track chat_opened settings', 'open', 'identify', 'setTheme auto', 'reset']);
  });

  test('the unread count follows the widget', () async {
    final seen = <int>[];
    final sub = Hailbell.unreadCountStream.listen(seen.add);
    fake.emit('unread', 5.toJS);
    await settle();
    expect(Hailbell.unreadCount.value, 5);
    expect(seen.last, 5);
    await sub.cancel();
  });

  test('a Firebase sign-in asks Dart for a fresh token', () async {
    await Hailbell.identify(email: 'a@b.co', firebaseIdToken: () async => 'fb-token');
    expect(identifyArgs(fake), {'email': 'a@b.co', 'firebaseIdToken': 'fb-token'});
  });

  test('an offer tap opens the paywall, and a purchase reaches the card', () async {
    var purchased = 0;
    final placements = <String>[];
    Hailbell.onPaywall = (placement, done) {
      placements.add(placement);
      done();
    };
    final offer = JSObject()
      ..['placement'] = 'winback'.toJS
      ..['purchased'] = (() => purchased++).toJS;
    fake.emit('offer', offer);
    await settle();
    expect(placements, ['winback']);
    expect(purchased, 1);
  });

  test('a failed delete throws, so the app stops before deleting the account', () async {
    fake.failDelete = true;
    await expectLater(Hailbell.deleteData(), throwsA(isA<HailbellException>().having((e) => e.code, 'code', 'delete_failed')));
    fake.failDelete = false;
    await Hailbell.deleteData();
  });

  test('calls with no web meaning are safe no-ops', () async {
    fake.calls.clear();
    await Hailbell.setPushToken('fcm-token');
    await Hailbell.trackScreen('Settings');
    await Hailbell.log('line');
    await Hailbell.logRequest(method: 'GET', url: 'https://x.test', status: 500);
    await Hailbell.reportBug();
    Hailbell.shakeToReport = true;
    Hailbell.asksForNotifications = false;
    await Hailbell.setPaywallPlacements(['winback']);
    await Hailbell.setTeamPhoto(null);
    expect(await Hailbell.handleNotification({'hailbell': '1'}), isFalse);
    expect(await HailbellPush.requestPermission(), isFalse);
    expect(await HailbellPush.canNotify(), isFalse);
    expect(await HailbellPush.handleMessage({'hb': '1'}), isTrue);
    await HailbellPush.setTags({'a': 'b'});
    await HailbellPush.setMarketing(true);
    await HailbellPush.optOut();
    await HailbellPush.clearBadge();
    await HailbellPush.setAndroidOffersChannel('offers');
    HailbellPush.onOpen = (_) async => false;
    await settle();
    expect(fake.calls, isEmpty);
  });
}
