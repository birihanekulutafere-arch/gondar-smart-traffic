import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

class ConnectivityMonitor {
  static final ConnectivityMonitor _instance = ConnectivityMonitor._internal();
  factory ConnectivityMonitor() => _instance;
  ConnectivityMonitor._internal();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _debounceTimer;
  bool _wasConnected = true;

  /// Callback when connectivity is restored
  Function()? onConnectivityRestored;

  /// Start monitoring connectivity changes
  void startMonitoring() {
    _subscription?.cancel();

    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      _handleConnectivityChange(results);
    });

    debugPrint('ConnectivityMonitor started');
  }

  void _handleConnectivityChange(List<ConnectivityResult> results) {
    final isConnected = results.any((result) =>
        result == ConnectivityResult.wifi ||
        result == ConnectivityResult.mobile ||
        result == ConnectivityResult.ethernet);

    debugPrint('Connectivity changed: $results (connected: $isConnected)');

    // Detect reconnection (was disconnected, now connected)
    if (!_wasConnected && isConnected) {
      debugPrint('Connectivity restored! Triggering sync...');
      _triggerDebouncedSync();
    }

    _wasConnected = isConnected;
  }

  void _triggerDebouncedSync() {
    // Cancel any existing debounce timer
    _debounceTimer?.cancel();

    // Set 10-second debounce to prevent rapid-fire syncs
    _debounceTimer = Timer(const Duration(seconds: 10), () {
      debugPrint('Debounced sync triggered');
      onConnectivityRestored?.call();
    });
  }

  /// Check current connectivity status
  Future<bool> isConnected() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return results.any((result) =>
          result == ConnectivityResult.wifi ||
          result == ConnectivityResult.mobile ||
          result == ConnectivityResult.ethernet);
    } catch (e) {
      debugPrint('Failed to check connectivity: $e');
      return false;
    }
  }

  /// Stop monitoring
  void dispose() {
    _subscription?.cancel();
    _debounceTimer?.cancel();
  }
}