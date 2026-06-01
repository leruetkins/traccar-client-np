import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_background_geolocation/flutter_background_geolocation.dart' as bg;
import 'package:traccar_client/main.dart';
import 'package:traccar_client/mqtt_service.dart';
import 'package:traccar_client/password_service.dart';
import 'package:traccar_client/qr_code_screen.dart';
import 'package:wakelock_partial_android/wakelock_partial_android.dart';

import 'l10n/app_localizations.dart';
import 'preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool advanced = false;
  bool mqttSettings = false;
  bool mqttAdvanced = false;

  String _getAccuracyLabel(String? key) {
    return switch (key) {
      'highest' => AppLocalizations.of(context)!.highestAccuracyLabel,
      'high' => AppLocalizations.of(context)!.highAccuracyLabel,
      'low' => AppLocalizations.of(context)!.lowAccuracyLabel,
      _ => AppLocalizations.of(context)!.mediumAccuracyLabel,
    };
  }

  String _getProtocolModeLabel(String mode) {
    return switch (mode) {
      'mqtt' => 'MQTT Only',
      'both' => 'HTTP + MQTT',
      _ => 'HTTP Only (Traccar)',
    };
  }

  Future<void> _editSetting(String title, String key, bool isInt) async {
    final initialValue = isInt
        ? Preferences.instance.getInt(key)?.toString() ?? '0'
        : Preferences.instance.getString(key) ?? '';

    final controller = TextEditingController(text: initialValue);
    final errorMessage = AppLocalizations.of(context)!.invalidValue;

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: TextField(
          controller: controller,
          keyboardType: isInt ? TextInputType.number : TextInputType.text,
          inputFormatters: isInt ? [FilteringTextInputFormatter.digitsOnly] : [],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context)!.cancelButton),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(AppLocalizations.of(context)!.saveButton),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      if (key == Preferences.url) {
        final uri = Uri.tryParse(result);
        if (uri == null || uri.host.isEmpty || !(uri.scheme == 'http' || uri.scheme == 'https')) {
          messengerKey.currentState?.showSnackBar(SnackBar(content: Text(errorMessage)));
          return;
        }
      }
      if (isInt) {
        int? intValue = int.tryParse(result);
        if (intValue != null) {
          if (key == Preferences.heartbeat && intValue > 0 && intValue < 60) {
            intValue = 60; // minimum heartbeat is 60 seconds
          }
          await Preferences.instance.setInt(key, intValue);
        }
      } else {
        await Preferences.instance.setString(key, result);
      }
      await bg.BackgroundGeolocation.setConfig(Preferences.geolocationConfig(true));
      setState(() {});
    }
  }

  Future<void> _changePassword() async {
    final controller = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        content: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: AppLocalizations.of(context)!.passwordLabel),
          obscureText: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context)!.cancelButton),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppLocalizations.of(context)!.saveButton),
          ),
        ],
      ),
    );
    if (result == true) {
      await PasswordService.setPassword(controller.text);
    }
  }

  Widget _buildListTile(String title, String key, bool isInt) {
    String? value;
    if (isInt) {
      final intValue = Preferences.instance.getInt(key);
      if (intValue != null && intValue > 0) {
        value = intValue.toString();
      } else {
        value = AppLocalizations.of(context)!.disabledValue;
      }
    } else {
      value = Preferences.instance.getString(key);
    }
    return ListTile(
      title: Text(title),
      subtitle: Text(value ?? ''),
      onTap: () => _editSetting(title, key, isInt),
    );
  }

  Widget _buildAccuracyListTile() {
    final accuracyOptions = ['highest', 'high', 'medium', 'low'];
    return ListTile(
      title: Text(AppLocalizations.of(context)!.accuracyLabel),
      subtitle: Text(_getAccuracyLabel(Preferences.instance.getString(Preferences.accuracy))),
      onTap: () async {
        final selectedAccuracy = await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(AppLocalizations.of(context)!.accuracyLabel),
            children: accuracyOptions.map((option) => SimpleDialogOption(
              child: Text(_getAccuracyLabel(option)),
              onPressed: () => Navigator.pop(context, option),
            )).toList(),
          ),
        );
        if (selectedAccuracy != null) {
          await Preferences.instance.setString(Preferences.accuracy, selectedAccuracy);
          await bg.BackgroundGeolocation.setConfig(Preferences.geolocationConfig(true));
          setState(() {});
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isHighestAccuracy = Preferences.instance.getString(Preferences.accuracy) == 'highest';
    final distance = Preferences.instance.getInt(Preferences.distance);
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.settingsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const QrCodeScreen()));
              setState(() {});
            },
          ),
        ],
      ),
      body: ListView(
        children: [
          _buildListTile(AppLocalizations.of(context)!.idLabel, Preferences.id, false),
          _buildListTile(AppLocalizations.of(context)!.urlLabel, Preferences.url, false),
          _buildAccuracyListTile(),
          _buildListTile(AppLocalizations.of(context)!.distanceLabel, Preferences.distance, true),
          if (isHighestAccuracy || Platform.isAndroid && distance == 0)
            _buildListTile(AppLocalizations.of(context)!.intervalLabel, Preferences.interval, true),
          if (isHighestAccuracy)
            _buildListTile(AppLocalizations.of(context)!.angleLabel, Preferences.angle, true),
          _buildListTile(AppLocalizations.of(context)!.heartbeatLabel, Preferences.heartbeat, true),
          SwitchListTile(
            title: Text(AppLocalizations.of(context)!.advancedLabel),
            value: advanced,
            onChanged: (value) {
              setState(() => advanced = value);
            },
          ),
          if (advanced)
            _buildListTile(AppLocalizations.of(context)!.fastestIntervalLabel, Preferences.fastestInterval, true),
          if (advanced)
            SwitchListTile(
              title: Text(AppLocalizations.of(context)!.bufferLabel),
              value: Preferences.instance.getBool(Preferences.buffer) ?? true,
              onChanged: (value) async {
                await Preferences.instance.setBool(Preferences.buffer, value);
                await bg.BackgroundGeolocation.setConfig(Preferences.geolocationConfig(true));
                setState(() {});
              },
            ),
          if (advanced && Platform.isAndroid)
            SwitchListTile(
              title: Text(AppLocalizations.of(context)!.wakelockLabel),
              value: Preferences.instance.getBool(Preferences.wakelock) ?? false,
              onChanged: (value) async {
                await Preferences.instance.setBool(Preferences.wakelock, value);
                if (value) {
                  final state = await bg.BackgroundGeolocation.state;
                  if (state.isMoving == true) {
                    WakelockPartialAndroid.acquire();
                  }
                } else {
                  WakelockPartialAndroid.release();
                }
                setState(() {});
              },
            ),
          if (advanced)
            SwitchListTile(
              title: Text(AppLocalizations.of(context)!.stopDetectionLabel),
              value: Preferences.instance.getBool(Preferences.stopDetection) ?? true,
              onChanged: (value) async {
                await Preferences.instance.setBool(Preferences.stopDetection, value);
                await bg.BackgroundGeolocation.setConfig(Preferences.geolocationConfig(true));
                setState(() {});
              },
            ),
          if (advanced)
            ListTile(
              title: Text(AppLocalizations.of(context)!.passwordLabel),
              onTap: _changePassword,
            ),
          const Divider(),
          ListTile(
            title: const Text('Protocol Mode'),
            subtitle: Text(_getProtocolModeLabel(
              Preferences.instance.getString(Preferences.protocolMode) ?? 'http',
            )),
            onTap: () async {
              final selectedMode = await showDialog<String>(
                context: context,
                builder: (context) => SimpleDialog(
                  title: const Text('Select Protocol Mode'),
                  children: [
                    SimpleDialogOption(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('HTTP Only', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                            'Send to Traccar server only',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      onPressed: () => Navigator.pop(context, 'http'),
                    ),
                    SimpleDialogOption(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('MQTT Only', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                            'Send to MQTT broker only',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      onPressed: () => Navigator.pop(context, 'mqtt'),
                    ),
                    SimpleDialogOption(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Both (HTTP + MQTT)', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                            'Send to both simultaneously',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      onPressed: () => Navigator.pop(context, 'both'),
                    ),
                  ],
                ),
              );
              if (selectedMode != null) {
                await Preferences.instance.setString(Preferences.protocolMode, selectedMode);
                // Enable MQTT if mode is mqtt or both
                if (selectedMode == 'mqtt' || selectedMode == 'both') {
                  await Preferences.instance.setBool(Preferences.mqttEnabled, true);
                  await MqttService.connect();
                }
                setState(() {});
              }
            },
          ),
          const Divider(),
          SwitchListTile(
            title: const Text('MQTT'),
            subtitle: Text(Preferences.instance.getBool(Preferences.mqttEnabled) ?? false
                ? 'Enabled'
                : 'Disabled'),
            value: Preferences.instance.getBool(Preferences.mqttEnabled) ?? false,
            onChanged: (value) async {
              await Preferences.instance.setBool(Preferences.mqttEnabled, value);
              if (value) {
                await MqttService.connect();
                // Update protocol mode if it was http-only
                final currentMode = Preferences.instance.getString(Preferences.protocolMode) ?? 'http';
                if (currentMode == 'http') {
                  await Preferences.instance.setString(Preferences.protocolMode, 'both');
                }
              } else {
                await MqttService.disconnect();
                // Update protocol mode if it was mqtt-only
                final currentMode = Preferences.instance.getString(Preferences.protocolMode) ?? 'http';
                if (currentMode == 'mqtt') {
                  await Preferences.instance.setString(Preferences.protocolMode, 'http');
                }
              }
              setState(() {});
            },
          ),
          if (Preferences.instance.getBool(Preferences.mqttEnabled) ?? false)
            SwitchListTile(
              title: const Text('MQTT Settings'),
              value: mqttSettings,
              onChanged: (value) {
                setState(() => mqttSettings = value);
              },
            ),
          if (mqttSettings && (Preferences.instance.getBool(Preferences.mqttEnabled) ?? false)) ...[
            _buildListTile('MQTT Server', Preferences.mqttServer, false),
            _buildListTile('MQTT Port', Preferences.mqttPort, true),
            ListTile(
              title: const Text('MQTT Version'),
              subtitle: Text(Preferences.instance.getString(Preferences.mqttVersion) ?? 'v3'),
              onTap: () async {
                final selectedVersion = await showDialog<String>(
                  context: context,
                  builder: (context) => SimpleDialog(
                    title: const Text('MQTT Version'),
                    children: [
                      SimpleDialogOption(
                        child: const Text('MQTT v3.1.1'),
                        onPressed: () => Navigator.pop(context, 'v3'),
                      ),
                      SimpleDialogOption(
                        child: const Text('MQTT v5'),
                        onPressed: () => Navigator.pop(context, 'v5'),
                      ),
                    ],
                  ),
                );
                if (selectedVersion != null) {
                  await Preferences.instance.setString(Preferences.mqttVersion, selectedVersion);
                  await MqttService.disconnect();
                  setState(() {});
                }
              },
            ),
            SwitchListTile(
              title: const Text('Use TLS/SSL'),
              subtitle: Text(Preferences.instance.getBool(Preferences.mqttUseTls) ?? false
                  ? 'Secure connection (port 8883 recommended)'
                  : 'Insecure connection (port 1883)'),
              value: Preferences.instance.getBool(Preferences.mqttUseTls) ?? false,
              onChanged: (value) async {
                await Preferences.instance.setBool(Preferences.mqttUseTls, value);
                if (value && (Preferences.instance.getInt(Preferences.mqttPort) ?? 1883) == 1883) {
                  await Preferences.instance.setInt(Preferences.mqttPort, 8883);
                }
                await MqttService.disconnect();
                setState(() {});
              },
            ),
            _buildListTile('MQTT Username', Preferences.mqttUsername, false),
            ListTile(
              title: const Text('MQTT Password'),
              subtitle: Text(
                Preferences.instance.getString(Preferences.mqttPassword)?.isNotEmpty == true
                    ? '••••••••'
                    : 'Not set',
              ),
              onTap: () => _editSetting('MQTT Password', Preferences.mqttPassword, false),
            ),
            _buildListTile('MQTT Topic', Preferences.mqttTopic, false),
            SwitchListTile(
              title: const Text('Advanced TLS Settings'),
              value: mqttAdvanced,
              onChanged: (value) {
                setState(() => mqttAdvanced = value);
              },
            ),
            if (mqttAdvanced) ...[
              ListTile(
                title: const Text('CA Certificate'),
                subtitle: Text(
                  Preferences.instance.getString(Preferences.mqttCaCert)?.isNotEmpty == true
                      ? 'Certificate loaded'
                      : 'Not set (uses system CA)',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: () async {
                    await Preferences.instance.setString(Preferences.mqttCaCert, '');
                    setState(() {});
                  },
                ),
                onTap: () => _editCertificate('CA Certificate', Preferences.mqttCaCert),
              ),
              ListTile(
                title: const Text('Client Certificate'),
                subtitle: Text(
                  Preferences.instance.getString(Preferences.mqttClientCert)?.isNotEmpty == true
                      ? 'Certificate loaded'
                      : 'Not set',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: () async {
                    await Preferences.instance.setString(Preferences.mqttClientCert, '');
                    setState(() {});
                  },
                ),
                onTap: () => _editCertificate('Client Certificate', Preferences.mqttClientCert),
              ),
              ListTile(
                title: const Text('Client Private Key'),
                subtitle: Text(
                  Preferences.instance.getString(Preferences.mqttClientKey)?.isNotEmpty == true
                      ? 'Key loaded'
                      : 'Not set',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: () async {
                    await Preferences.instance.setString(Preferences.mqttClientKey, '');
                    setState(() {});
                  },
                ),
                onTap: () => _editCertificate('Client Private Key', Preferences.mqttClientKey),
              ),
              ListTile(
                title: const Text('Private Key Password'),
                subtitle: Text(
                  Preferences.instance.getString(Preferences.mqttClientKeyPassword)?.isNotEmpty == true
                      ? '••••••••'
                      : 'Not set',
                ),
                onTap: () => _editSetting('Private Key Password', Preferences.mqttClientKeyPassword, false),
              ),
            ],
            ListTile(
              title: const Text('Connection Status'),
              subtitle: Text(MqttService.isConnected() 
                  ? 'Connected (${MqttService.getVersion()})' 
                  : 'Disconnected'),
              trailing: MqttService.isConnected()
                  ? const Icon(Icons.check_circle, color: Colors.green)
                  : const Icon(Icons.error, color: Colors.red),
            ),
            if (!MqttService.isConnected())
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: FilledButton.tonal(
                  onPressed: () async {
                    final connected = await MqttService.connect();
                    if (mounted) {
                      messengerKey.currentState?.showSnackBar(
                        SnackBar(
                          content: Text(connected
                              ? 'MQTT connected successfully'
                              : 'Failed to connect to MQTT broker'),
                        ),
                      );
                      setState(() {});
                    }
                  },
                  child: const Text('Test Connection'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _editCertificate(String title, String key) async {
    final controller = TextEditingController(
      text: Preferences.instance.getString(key) ?? '',
    );

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 10,
          decoration: InputDecoration(
            hintText: 'Paste PEM certificate/key here',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context)!.cancelButton),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(AppLocalizations.of(context)!.saveButton),
          ),
        ],
      ),
    );

    if (result != null) {
      await Preferences.instance.setString(key, result);
      await MqttService.disconnect();
      setState(() {});
    }
  }
}
