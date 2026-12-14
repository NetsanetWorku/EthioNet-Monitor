import 'dart:async';
//import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';

class NetworkService {
  static const String testUrl =
      'https://speed.cloudflare.com/__down?bytes=5000000';

  // Measure download speed
  Future<double> measureDownloadSpeed() async {
    final stopwatch = Stopwatch()..start();

    final response = await http
        .get(Uri.parse(testUrl))
        .timeout(const Duration(seconds: 30));

    stopwatch.stop();

    if (response.statusCode != 200) {
      throw Exception('Download test failed');
    }

    final megabits = response.bodyBytes.length * 8 / 1000000;
    final seconds = stopwatch.elapsedMilliseconds / 1000;

    if (seconds <= 0) {
      throw Exception('Invalid download measurement');
    }

    return double.parse((megabits / seconds).toStringAsFixed(2));
  }

  // Measure upload speed
  Future<double> measureUploadSpeed() async {
    const testDataSize = 1000000;
    final data = List<int>.filled(testDataSize, 65);

    final stopwatch = Stopwatch()..start();

    final response = await http
        .post(
          Uri.parse('https://speed.cloudflare.com/__up'),
          headers: {'Content-Type': 'application/octet-stream'},
          body: data,
        )
        .timeout(const Duration(seconds: 30));

    stopwatch.stop();

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Upload test failed');
    }

    final megabits = testDataSize * 8 / 1000000;
    final seconds = stopwatch.elapsedMilliseconds / 1000;

    if (seconds <= 0) {
      throw Exception('Invalid upload measurement');
    }

    return double.parse((megabits / seconds).toStringAsFixed(2));
  }

  // Measure HTTP response latency
  Future<int> measureLatency() async {
    final stopwatch = Stopwatch()..start();

    final response = await http
        .get(Uri.parse('https://speed.cloudflare.com/'))
        .timeout(const Duration(seconds: 15));

    stopwatch.stop();

    if (response.statusCode < 200 || response.statusCode >= 400) {
      throw Exception('Latency test failed');
    }

    return stopwatch.elapsedMilliseconds;
  }

  // Detect connection type
  Future<String> getConnectionType() async {
    final results = await Connectivity().checkConnectivity();

    if (results.contains(ConnectivityResult.wifi)) {
      return 'Wi-Fi';
    }

    if (results.contains(ConnectivityResult.mobile)) {
      return 'Mobile Data';
    }

    if (results.contains(ConnectivityResult.ethernet)) {
      return 'Ethernet';
    }

    return 'No connection';
  }
}
