import 'package:flutter/services.dart';

class SignalService {
  static const MethodChannel _channel = MethodChannel(
    'ethionet_monitor/signal',
  );

  Future<Map<String, dynamic>> getCellSignal() async {
    try {
      final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getCellSignal',
      );

      if (result == null) {
        throw Exception('No signal information received.');
      }

      return {
        'networkType': result['networkType'] ?? 'Unknown',
        'signalDbm': result['signalDbm'] ?? 0,
      };
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'Unable to read mobile signal.');
    } on MissingPluginException {
      throw Exception('Android signal service is not available.');
    }
  }

  String getSignalQuality(int dbm) {
    if (dbm >= -85) {
      return 'Excellent';
    } else if (dbm >= -95) {
      return 'Good';
    } else if (dbm >= -105) {
      return 'Fair';
    } else {
      return 'Poor';
    }
  }
}
