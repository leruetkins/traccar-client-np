import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_background_geolocation/flutter_background_geolocation.dart' as bg;
import 'package:mqtt_client/mqtt_client.dart' as mqtt3;
import 'package:mqtt_client/mqtt_server_client.dart' as mqtt3;
import 'package:mqtt5_client/mqtt5_client.dart' as mqtt5;
import 'package:mqtt5_client/mqtt5_server_client.dart' as mqtt5;
import 'package:traccar_client/preferences.dart';

enum MqttProtocolVersion { v3, v5 }

class MqttService {
  static mqtt3.MqttServerClient? _clientV3;
  static mqtt5.MqttServerClient? _clientV5;
  static bool _isConnecting = false;
  static MqttProtocolVersion _version = MqttProtocolVersion.v3;

  static Future<void> init() async {
    final enabled = Preferences.instance.getBool(Preferences.mqttEnabled) ?? false;
    if (enabled) {
      await connect();
    }
  }

  static Future<bool> connect() async {
    if (_isConnecting) return false;
    
    final versionString = Preferences.instance.getString(Preferences.mqttVersion) ?? 'v3';
    _version = versionString == 'v5' ? MqttProtocolVersion.v5 : MqttProtocolVersion.v3;

    if (_version == MqttProtocolVersion.v5) {
      return _connectV5();
    } else {
      return _connectV3();
    }
  }

  static Future<bool> _connectV3() async {
    if (_clientV3?.connectionStatus?.state == mqtt3.MqttConnectionState.connected) {
      return true;
    }

    final server = Preferences.instance.getString(Preferences.mqttServer);
    final port = Preferences.instance.getInt(Preferences.mqttPort) ?? 1883;
    final username = Preferences.instance.getString(Preferences.mqttUsername);
    final password = Preferences.instance.getString(Preferences.mqttPassword);
    final clientId = Preferences.instance.getString(Preferences.id) ?? 'traccar_client';
    final useTls = Preferences.instance.getBool(Preferences.mqttUseTls) ?? false;

    if (server == null || server.isEmpty) {
      developer.log('MQTT server not configured');
      return false;
    }

    _isConnecting = true;

    try {
      _clientV3 = mqtt3.MqttServerClient(server, clientId);
      _clientV3!.port = port;
      _clientV3!.logging(on: false);
      _clientV3!.keepAlivePeriod = 60;
      _clientV3!.autoReconnect = true;
      _clientV3!.onAutoReconnect = _onAutoReconnect;
      _clientV3!.onAutoReconnected = _onAutoReconnected;
      _clientV3!.onDisconnected = _onDisconnected;

      if (useTls) {
        _clientV3!.secure = true;
        _clientV3!.securityContext = await _createSecurityContext();
      }

      final connMessage = mqtt3.MqttConnectMessage()
          .withClientIdentifier(clientId)
          .startClean()
          .withWillQos(mqtt3.MqttQos.atLeastOnce);

      if (username != null && username.isNotEmpty) {
        connMessage.authenticateAs(username, password ?? '');
      }

      _clientV3!.connectionMessage = connMessage;

      developer.log('MQTT v3 connecting to $server:$port (TLS: $useTls)');
      await _clientV3!.connect();

      if (_clientV3!.connectionStatus?.state == mqtt3.MqttConnectionState.connected) {
        developer.log('MQTT v3 connected successfully');
        _isConnecting = false;
        return true;
      } else {
        developer.log('MQTT v3 connection failed: ${_clientV3!.connectionStatus}');
        _clientV3 = null;
        _isConnecting = false;
        return false;
      }
    } catch (e) {
      developer.log('MQTT v3 connection error', error: e);
      _clientV3 = null;
      _isConnecting = false;
      return false;
    }
  }

  static Future<bool> _connectV5() async {
    if (_clientV5?.connectionStatus?.state == mqtt5.MqttConnectionState.connected) {
      return true;
    }

    final server = Preferences.instance.getString(Preferences.mqttServer);
    final port = Preferences.instance.getInt(Preferences.mqttPort) ?? 1883;
    final username = Preferences.instance.getString(Preferences.mqttUsername);
    final password = Preferences.instance.getString(Preferences.mqttPassword);
    final clientId = Preferences.instance.getString(Preferences.id) ?? 'traccar_client';
    final useTls = Preferences.instance.getBool(Preferences.mqttUseTls) ?? false;

    if (server == null || server.isEmpty) {
      developer.log('MQTT server not configured');
      return false;
    }

    _isConnecting = true;

    try {
      _clientV5 = mqtt5.MqttServerClient(server, clientId);
      _clientV5!.port = port;
      _clientV5!.logging(on: false);
      _clientV5!.keepAlivePeriod = 60;
      _clientV5!.autoReconnect = true;
      _clientV5!.onAutoReconnect = _onAutoReconnect;
      _clientV5!.onAutoReconnected = _onAutoReconnected;
      _clientV5!.onDisconnected = _onDisconnected;

      if (useTls) {
        _clientV5!.secure = true;
        _clientV5!.securityContext = await _createSecurityContext();
      }

      final connMessage = mqtt5.MqttConnectMessage()
          .withClientIdentifier(clientId)
          .startClean();

      if (username != null && username.isNotEmpty) {
        connMessage.authenticateAs(username, password ?? '');
      }

      _clientV5!.connectionMessage = connMessage;

      developer.log('MQTT v5 connecting to $server:$port (TLS: $useTls)');
      await _clientV5!.connect();

      if (_clientV5!.connectionStatus?.state == mqtt5.MqttConnectionState.connected) {
        developer.log('MQTT v5 connected successfully');
        _isConnecting = false;
        return true;
      } else {
        developer.log('MQTT v5 connection failed: ${_clientV5!.connectionStatus}');
        _clientV5 = null;
        _isConnecting = false;
        return false;
      }
    } catch (e) {
      developer.log('MQTT v5 connection error', error: e);
      _clientV5 = null;
      _isConnecting = false;
      return false;
    }
  }

  static Future<SecurityContext> _createSecurityContext() async {
    final context = SecurityContext.defaultContext;
    
    // Load CA certificate if provided
    final caCert = Preferences.instance.getString(Preferences.mqttCaCert);
    if (caCert != null && caCert.isNotEmpty) {
      try {
        context.setTrustedCertificatesBytes(Uint8List.fromList(caCert.codeUnits));
        developer.log('MQTT: CA certificate loaded');
      } catch (e) {
        developer.log('MQTT: Failed to load CA certificate', error: e);
      }
    }

    // Load client certificate if provided
    final clientCert = Preferences.instance.getString(Preferences.mqttClientCert);
    if (clientCert != null && clientCert.isNotEmpty) {
      try {
        context.useCertificateChainBytes(Uint8List.fromList(clientCert.codeUnits));
        developer.log('MQTT: Client certificate loaded');
      } catch (e) {
        developer.log('MQTT: Failed to load client certificate', error: e);
      }
    }

    // Load client private key if provided
    final clientKey = Preferences.instance.getString(Preferences.mqttClientKey);
    final clientKeyPassword = Preferences.instance.getString(Preferences.mqttClientKeyPassword);
    if (clientKey != null && clientKey.isNotEmpty) {
      try {
        context.usePrivateKeyBytes(
          Uint8List.fromList(clientKey.codeUnits),
          password: clientKeyPassword,
        );
        developer.log('MQTT: Client private key loaded');
      } catch (e) {
        developer.log('MQTT: Failed to load client private key', error: e);
      }
    }

    return context;
  }

  static void _onAutoReconnect() {
    developer.log('MQTT auto reconnecting...');
  }

  static void _onAutoReconnected() {
    developer.log('MQTT auto reconnected');
  }

  static void _onDisconnected() {
    developer.log('MQTT disconnected');
  }

  static Future<void> disconnect() async {
    if (_clientV3 != null) {
      developer.log('MQTT v3 disconnecting');
      _clientV3!.disconnect();
      _clientV3 = null;
    }
    if (_clientV5 != null) {
      developer.log('MQTT v5 disconnecting');
      _clientV5!.disconnect();
      _clientV5 = null;
    }
  }

  static Future<bool> publishLocation(bg.Location location) async {
    if (!isConnected()) {
      final connected = await connect();
      if (!connected) return false;
    }

    final topic = Preferences.instance.getString(Preferences.mqttTopic) ?? 
                  'traccar/${Preferences.instance.getString(Preferences.id)}/location';

    final payload = _buildPayload(location);

    try {
      final builder = mqtt3.MqttClientPayloadBuilder();
      builder.addString(jsonEncode(payload));

      if (_version == MqttProtocolVersion.v5 && _clientV5 != null) {
        _clientV5!.publishMessage(
          topic,
          mqtt5.MqttQos.atLeastOnce,
          builder.payload!,
        );
      } else if (_clientV3 != null) {
        _clientV3!.publishMessage(
          topic,
          mqtt3.MqttQos.atLeastOnce,
          builder.payload!,
        );
      }

      developer.log('MQTT published to $topic');
      return true;
    } catch (e) {
      developer.log('MQTT publish error', error: e);
      return false;
    }
  }

  static Map<String, dynamic> _buildPayload(bg.Location location) {
    return {
      'device_id': Preferences.instance.getString(Preferences.id),
      'timestamp': location.timestamp,
      'coords': {
        'latitude': location.coords.latitude,
        'longitude': location.coords.longitude,
        'accuracy': location.coords.accuracy,
        'speed': location.coords.speed,
        'heading': location.coords.heading,
        'altitude': location.coords.altitude,
      },
      'is_moving': location.isMoving,
      'odometer': location.odometer,
      'event': location.event,
      'battery': {
        'level': location.battery.level,
        'is_charging': location.battery.isCharging,
      },
      'activity': {
        'type': location.activity.type,
      },
    };
  }

  static bool isConnected() {
    if (_version == MqttProtocolVersion.v5) {
      return _clientV5?.connectionStatus?.state == mqtt5.MqttConnectionState.connected;
    } else {
      return _clientV3?.connectionStatus?.state == mqtt3.MqttConnectionState.connected;
    }
  }

  static String getVersion() {
    return _version == MqttProtocolVersion.v5 ? 'v5' : 'v3';
  }
}
