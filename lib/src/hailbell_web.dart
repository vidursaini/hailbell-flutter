import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:web/web.dart' as web;

/// The web side of the plugin. Flutter registers it in web builds only.
///
/// It loads Hailbell's web widget (`widget.js`, the same script websites add with a script tag) and
/// answers the same channel calls as the iOS and Android plugins, so the Dart API is unchanged. Calls
/// with no meaning in a browser (push tokens, notification taps, bug reports, the team photo) do
/// nothing and return what "off" means: false for permission checks, null otherwise.
class HailbellWeb {
  HailbellWeb._(this._channel);

  final MethodChannel _channel;
  final StreamController<int> _unread = StreamController<int>.broadcast();

  /// The widget once `widget.js` has loaded, or null when it couldn't load (blocked or offline).
  Future<_Widget?>? _widget;

  /// Calls made before [configure]: applied once the widget is there.
  final Map<String, Object?> _pendingIdentity = {};
  String? _theme;

  bool _paywallEnabled = false;
  int _offerCount = 0;
  final Map<String, JSFunction> _offers = {};

  /// Called by the web plugin registrant that Flutter generates.
  static void registerWith(Registrar registrar) {
    final channel = MethodChannel('hailbell', const StandardMethodCodec(), registrar);
    final plugin = HailbellWeb._(channel);
    channel.setMethodCallHandler(plugin._handle);
    PluginEventChannel<int>('hailbell/unread_count', const StandardMethodCodec(), registrar)
        .setController(plugin._unread);
  }

  Future<Object?> _handle(MethodCall call) async {
    final args = call.arguments is Map ? Map<Object?, Object?>.from(call.arguments as Map) : const {};
    switch (call.method) {
      case 'configure':
        _widget ??= _load(args['appId'] as String, args['baseUrl'] as String? ?? 'https://api.hailbell.com');
        // Returns at once, so app start doesn't wait for the script. Later calls wait for it.
        return null;
      case 'open':
        (await _widget)?.open();
        return null;
      case 'identify':
        final next = <String, Object?>{
          for (final key in const ['userId', 'name', 'email', 'identityToken'])
            if (args[key] != null) key: args[key],
        };
        if (args['firebase'] == true) {
          // Asks the Dart side for a fresh Firebase ID token, like the native SDKs do.
          final token = await _channel.invokeMethod<String>('firebaseIdToken');
          if (token != null) next['firebaseIdToken'] = token;
        }
        await _identify(next, 'identify_failed');
        return null;
      case 'setMetadata':
        final metadata = Map<Object?, Object?>.from(args['metadata'] as Map? ?? const {});
        await _identify({'metadata': metadata}, 'metadata_failed');
        return null;
      case 'track':
        final w = await _widget;
        if (w == null) return null;
        final props = Map<Object?, Object?>.from(args['properties'] as Map? ?? const {});
        unawaited(w.track(args['event'] as String, props.jsify()! as JSObject).toDart.then((_) {}, onError: (Object _) {}));
        return null;
      case 'reset':
        _pendingIdentity.clear();
        final w = await _widget;
        if (w != null) await _run(w.reset(), 'reset_failed');
        return null;
      case 'deleteData':
        final w = await _widget;
        if (w == null && _widget != null) throw PlatformException(code: 'delete_failed', message: 'The Hailbell widget could not load.');
        if (w != null) await _run(w.deleteData(), 'delete_failed');
        _pendingIdentity.clear();
        return null;
      case 'setDarkMode':
        final value = args['value'] as bool?;
        _theme = value == null ? 'auto' : (value ? 'dark' : 'light');
        if (_widget != null) (await _widget)?.setTheme(_theme!);
        return null;
      case 'setPaywallHandler':
        _paywallEnabled = args['enabled'] == true;
        return null;
      case 'paywallPurchased':
        _offers.remove(args['id'])?.callAsFunction();
        return null;
      case 'handleNotification':
      case 'push.requestPermission':
      case 'push.canNotify':
      case 'push.handleMessage':
        return false;
      // No web meaning. Browser push uses hailbell-push.js next to the widget (see the docs).
      case 'setPushToken':
      case 'trackScreen':
      case 'reportBug':
      case 'log':
      case 'logRequest':
      case 'setShakeToReport':
      case 'setPaywallPlacements':
      case 'setAsksForNotifications':
      case 'setTeamPhoto':
      case 'push.setTags':
      case 'push.setMarketing':
      case 'push.optOut':
      case 'push.setOpenHandler':
      case 'push.clearBadge':
      case 'push.setOffersChannel':
        return null;
      default:
        throw MissingPluginException('hailbell has no web method ${call.method}');
    }
  }

  Future<void> _identify(Map<String, Object?> next, String code) async {
    if (_widget == null) {
      _merge(_pendingIdentity, next);
      return;
    }
    final w = await _widget;
    if (w != null) await _run(w.identify(next.jsify()! as JSObject), code);
  }

  static void _merge(Map<String, Object?> into, Map<String, Object?> next) {
    final metadata = {...?(into['metadata'] as Map?), ...?(next['metadata'] as Map?)};
    into.addAll(next);
    if (metadata.isNotEmpty) into['metadata'] = metadata;
  }

  static Future<void> _run(JSPromise<JSAny?> promise, String code) async {
    try {
      await promise.toDart;
    } catch (e) {
      throw PlatformException(code: code, message: e.toString());
    }
  }

  Future<_Widget?> _load(String appId, String baseUrl) async {
    var w = _hailbell;
    if (w == null) {
      final script = web.HTMLScriptElement()
        ..src = '${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/widget.js'
        ..async = true;
      script.setAttribute('data-app-id', appId);
      // The app opens the chat from its own button with Hailbell.open(), as on iOS and Android.
      script.setAttribute('data-launcher', 'none');
      if (_theme != null) script.setAttribute('data-theme', _theme!);
      final loaded = Completer<bool>();
      script.onload = ((web.Event _) => loaded.complete(true)).toJS;
      script.onerror = ((web.Event _) => loaded.complete(false)).toJS;
      web.document.head!.append(script);
      if (await loaded.future) w = _hailbell;
      if (w == null) {
        web.console.warn('Hailbell: $baseUrl/widget.js could not load, so the chat is off on this page.'.toJS);
        return null;
      }
    } else if (_theme != null) {
      w.setTheme(_theme!);
    }
    w.on('unread', ((JSNumber n) => _unread.add(n.toDartInt)).toJS);
    w.on('offer', ((_Offer offer) {
      if (!_paywallEnabled) return;
      final id = 'web-${++_offerCount}';
      _offers[id] = offer.purchased;
      unawaited(_channel.invokeMethod<bool>('paywall', {'placement': offer.placement, 'id': id}).then((handled) {
        if (handled != true) _offers.remove(id);
      }, onError: (Object _) => _offers.remove(id)));
    }).toJS);
    _unread.add(w.unread.toDartInt);
    if (_pendingIdentity.isNotEmpty) {
      final next = Map<String, Object?>.of(_pendingIdentity);
      _pendingIdentity.clear();
      await w.identify(next.jsify()! as JSObject).toDart.then((_) {}, onError: (Object _) {});
    }
    return w;
  }

  /// `window.Hailbell` when a widget is on the page (loaded by us or by the page's own script tag).
  static _Widget? get _hailbell {
    final w = _window.hailbell;
    return w != null && w.version != null ? w : null;
  }
}

@JS('window')
external _Window get _window;

extension type _Window._(JSObject _) implements JSObject {
  @JS('Hailbell')
  external _Widget? get hailbell;
}

/// The widget's public API (see widget.js).
extension type _Widget._(JSObject _) implements JSObject {
  external JSString? get version;
  external JSNumber get unread;
  external void open();
  external void setTheme(String theme);
  external JSPromise<JSAny?> identify(JSObject next);
  external JSPromise<JSAny?> track(String name, JSObject props);
  external JSPromise<JSAny?> reset();
  external JSPromise<JSAny?> deleteData();
  external JSObject on(String name, JSFunction fn);
}

/// What the widget passes to its `offer` listeners when an offer card is tapped.
extension type _Offer._(JSObject _) implements JSObject {
  external String get placement;
  external JSFunction get purchased;
}
