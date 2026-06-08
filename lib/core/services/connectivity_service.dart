// ignore_for_file: empty_catches

import 'dart:async';

import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

class ConnectivityService {
  /// =====================================================
  /// INTERNET CHECKER INSTANCE
  /// =====================================================

  static final InternetConnection _internetConnection = InternetConnection();

  /// =====================================================
  /// STREAM CONTROLLER
  /// =====================================================

  static final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  /// =====================================================
  /// CONNECTION SUBSCRIPTION
  /// =====================================================

  static StreamSubscription<InternetStatus>? _internetSubscription;

  /// =====================================================
  /// CURRENT STATUS
  /// =====================================================

  static bool _isOnline = false;

  static bool _initialized = false;

  static DateTime? _lastConnectedAt;

  static DateTime? _lastDisconnectedAt;

  static DateTime? _lastEmitAt;

  /// =====================================================
  /// GETTERS
  /// =====================================================

  static bool get isOnline => _isOnline;

  static bool get isOffline => !_isOnline;

  static Stream<bool> get connectionStream => _connectionController.stream;

  static DateTime? get lastConnectedAt => _lastConnectedAt;

  static DateTime? get lastDisconnectedAt => _lastDisconnectedAt;

  /// =====================================================
  /// INITIALIZE
  /// =====================================================

  static Future<void> initialize() async {
    try {
      if (_initialized) {

        return;
      }


      /// ===============================================
      /// INITIAL INTERNET CHECK
      /// ===============================================

      final initialStatus = await _internetConnection.hasInternetAccess.timeout(
        const Duration(
          seconds: 8,
        ),
      );

      _updateConnectionState(
        initialStatus,
      );

      /// ===============================================
      /// START LISTENING
      /// ===============================================

      _listenToInternetChanges();

      _initialized = true;

    } catch (e) {

      _updateConnectionState(false);
    }
  }

  /// =====================================================
  /// LISTEN INTERNET CHANGES
  /// =====================================================

  static void _listenToInternetChanges() {
    try {
      _internetSubscription?.cancel();

      _internetSubscription = _internetConnection.onStatusChange.listen(
        (InternetStatus status) {
          final connected = status == InternetStatus.connected;


          _updateConnectionState(
            connected,
          );
        },
        onError: (error) {

          _updateConnectionState(false);
        },
      );
    } catch (e) {
    }
  }

  /// =====================================================
  /// UPDATE CONNECTION STATE
  /// =====================================================

  static void _updateConnectionState(
    bool connected,
  ) {
    try {
      final previousStatus = _isOnline;

      /// PREVENT RAPID FLAPPING

      final now = DateTime.now();

      if (_lastEmitAt != null) {
        final diff = now.difference(_lastEmitAt!);

        if (diff.inMilliseconds < 1200) {
          return;
        }
      }

      _lastEmitAt = now;

      _isOnline = connected;

      /// ===============================================
      /// SAVE TIMESTAMPS
      /// ===============================================

      if (connected) {
        _lastConnectedAt = DateTime.now();

        /// VERIFY STABLE CONNECTION
        Future.delayed(
          const Duration(
            seconds: 2,
          ),
          () async {
            final stillOnline = await checkInternet();

            if (!stillOnline) {
              _updateConnectionState(
                false,
              );
            }
          },
        );
      } else {
        _lastDisconnectedAt = DateTime.now();
      }

      /// ===============================================
      /// EMIT EVENT ONLY IF STATUS CHANGED
      /// ===============================================

      if (previousStatus != connected) {
        _connectionController.add(
          connected,
        );
      }

    } catch (e) {
    }
  }

  /// =====================================================
  /// MANUAL INTERNET CHECK
  /// =====================================================

  static Future<bool> checkInternet() async {
    try {
      final result = await _internetConnection.hasInternetAccess.timeout(
        const Duration(
          seconds: 8,
        ),
      );

      _updateConnectionState(
        result,
      );

      return result;
    } catch (e) {

      _updateConnectionState(false);

      return false;
    }
  }

  /// =====================================================
  /// WAIT UNTIL CONNECTED
  /// =====================================================

  static Future<bool> waitForInternet({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      /// ALREADY ONLINE
      if (_isOnline) {
        return true;
      }


      final completer = Completer<bool>();

      late StreamSubscription subscription;

      /// ===============================================
      /// TIMEOUT
      /// ===============================================

      final timer = Timer(
        timeout,
        () {
          if (!completer.isCompleted) {
            completer.complete(false);
          }

          subscription.cancel();
        },
      );

      /// ===============================================
      /// LISTEN FOR INTERNET
      /// ===============================================

      subscription = connectionStream.listen(
        (connected) {
          if (connected && !completer.isCompleted) {
            completer.complete(true);

            timer.cancel();

            subscription.cancel();
          }
        },
      );

      return completer.future;
    } catch (e) {

      return false;
    }
  }

  /// =====================================================
  /// CHECK IF INTERNET IS STABLE
  /// =====================================================

  static Future<bool> hasStableInternet() async {
    try {
      /// FIRST CHECK
      final first = await checkInternet();

      if (!first) {
        return false;
      }

      /// WAIT SMALL DELAY
      await Future.delayed(
        const Duration(
          milliseconds: 1500,
        ),
      );

      /// SECOND CHECK
      final second = await checkInternet();

      return first && second;
    } catch (e) {

      return false;
    }
  }

  /// =====================================================
  /// CONNECTION STATUS TEXT
  /// =====================================================

  static String get connectionStatusText {
    return _isOnline ? "Online" : "Offline";
  }

  /// =====================================================
  /// CONNECTION STATUS JSON
  /// =====================================================

  static Map<String, dynamic> getConnectionInfo() {
    return {
      "is_online": _isOnline,
      "is_offline": !_isOnline,
      "last_connected_at": _lastConnectedAt?.toIso8601String(),
      "last_disconnected_at": _lastDisconnectedAt?.toIso8601String(),
    };
  }

  /// =====================================================
  /// FORCE REFRESH INTERNET STATUS
  /// =====================================================

  static Future<void> refreshStatus() async {
    await checkInternet();
  }

  /// =====================================================
  /// DEBUG PRINT
  /// =====================================================

  static void debugPrintStatus() {
  }

  /// =====================================================
  /// DISPOSE
  /// =====================================================

  static Future<void> dispose() async {
    try {
      await _internetSubscription?.cancel();

      if (!_connectionController.isClosed) {
        await _connectionController.close();
      }

    } catch (e) {
    }
  }
}
