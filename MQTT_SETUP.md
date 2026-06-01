# MQTT Setup Guide

## Overview

Traccar Client now supports sending location data via MQTT protocol in addition to HTTP. This allows integration with MQTT brokers like Mosquitto, HiveMQ, AWS IoT Core, Azure IoT Hub, and others.

## Supported Protocols

### MQTT Versions
- **MQTT v3.1.1** - Standard protocol, widely supported
- **MQTT v5** - Latest version with enhanced features (reason codes, user properties, etc.)

### Connection Types
- **TCP** - Standard unencrypted connection (port 1883)
- **TLS/SSL** - Encrypted connection (port 8883)
- Support for custom CA certificates
- Support for client certificate authentication (mutual TLS)

### QoS Levels
- **QoS 0** - At most once
- **QoS 1** - At least once (default, used in app)
- **QoS 2** - Exactly once

## Features

- **Dual Protocol Support**: Send location data via both HTTP and MQTT simultaneously
- **MQTT v3.1.1 and v5**: Choose the protocol version that fits your broker
- **TLS/SSL Support**: Secure connections with custom certificates
- **Client Certificate Authentication**: Mutual TLS for enhanced security
- **Auto-Reconnect**: Automatic reconnection to MQTT broker if connection is lost
- **Flexible Configuration**: Configure server, port, authentication, and custom topics
- **Connection Status**: Real-time connection status indicator in the app

## Configuration

### Protocol Mode Selection

Before configuring specific settings, choose your protocol mode:

1. **HTTP Only (Traccar)** - Send location data only to Traccar HTTP server
2. **MQTT Only** - Send location data only to MQTT broker
3. **Both (HTTP + MQTT)** - Send location data to both simultaneously

To select the mode:
1. Open **Settings** in the Traccar Client app
2. Find **Protocol Mode** option
3. Choose your preferred mode

### Basic Setup

#### For HTTP Mode:
1. Configure **Server URL** (e.g., `http://demo.traccar.org:5055`)
2. Set your **Device ID**

#### For MQTT Mode:
1. Enable **MQTT** toggle switch
2. Tap **MQTT Settings** to expand configuration options
3. Configure MQTT broker settings (see below)

#### For Both Modes:
1. Configure both HTTP and MQTT settings as described above

### MQTT Settings

#### Basic Settings
- **MQTT Server**: Hostname or IP address of your MQTT broker (e.g., `mqtt.example.com` or `192.168.1.100`)
- **MQTT Port**: Port number (default: `1883` for non-TLS, `8883` for TLS)
- **MQTT Version**: Choose between MQTT v3.1.1 or MQTT v5
- **Use TLS/SSL**: Enable secure encrypted connection
- **MQTT Username**: Username for authentication (optional)
- **MQTT Password**: Password for authentication (optional)
- **MQTT Topic**: Custom topic for publishing location data (default: `traccar/{device_id}/location`)

#### Advanced TLS Settings
- **CA Certificate**: Custom Certificate Authority certificate (PEM format)
- **Client Certificate**: Client certificate for mutual TLS authentication (PEM format)
- **Client Private Key**: Private key for client certificate (PEM format)
- **Private Key Password**: Password for encrypted private key (optional)

### Test Connection

After configuring the settings, use the **Test Connection** button to verify connectivity to your MQTT broker.

## Message Format

Location data is published as JSON with the following structure:

```json
{
  "device_id": "12345678",
  "timestamp": "2026-05-05T10:30:00.000Z",
  "coords": {
    "latitude": 37.7749,
    "longitude": -122.4194,
    "accuracy": 10.5,
    "speed": 5.2,
    "heading": 180.0,
    "altitude": 50.0
  },
  "is_moving": true,
  "odometer": 12345.67,
  "event": "motionchange",
  "battery": {
    "level": 0.85,
    "is_charging": false
  },
  "activity": {
    "type": "in_vehicle"
  }
}
```

## QR Code Configuration

You can configure MQTT settings via QR code by including these parameters:

```
traccar://config?mqtt_enabled=true&mqtt_server=mqtt.example.com&mqtt_port=1883&mqtt_username=user&mqtt_password=pass&mqtt_topic=custom/topic
```

## Popular MQTT Brokers

### Mosquitto (Self-hosted)
```
Server: your-server.com
Port: 1883
```

### HiveMQ Cloud
```
Server: your-cluster.hivemq.cloud
Port: 8883 (TLS)
Username: your-username
Password: your-password
```

### AWS IoT Core
```
Server: your-endpoint.iot.region.amazonaws.com
Port: 8883 (TLS)
Username: (use certificates)
Password: (use certificates)
```

### Azure IoT Hub
```
Server: your-hub.azure-devices.net
Port: 8883 (TLS)
Username: your-hub.azure-devices.net/{device_id}
Password: (SAS token)
```

## Troubleshooting

### Connection Failed

1. **Check server address**: Ensure the hostname/IP is correct and reachable
2. **Verify port**: Default is 1883 (non-TLS) or 8883 (TLS)
3. **Check credentials**: Verify username and password if authentication is required
4. **Firewall**: Ensure your firewall allows outbound connections on the MQTT port
5. **Network**: Verify your device has internet connectivity

### Messages Not Received

1. **Check topic**: Verify the topic matches your subscriber's topic filter
2. **QoS Level**: Messages are sent with QoS 1 (at least once delivery)
3. **Broker logs**: Check your MQTT broker logs for errors
4. **Connection status**: Verify the connection status shows "Connected" in the app

### Battery Impact

MQTT maintains a persistent connection which may impact battery life. Consider:
- Using a longer keep-alive interval (default: 60 seconds)
- Disabling MQTT when not needed
- Using the app's existing power optimization features

## Integration Examples

### Node-RED Flow

```json
[
  {
    "id": "mqtt-in",
    "type": "mqtt in",
    "topic": "traccar/+/location",
    "broker": "mqtt-broker",
    "name": "Traccar Location"
  },
  {
    "id": "json-parse",
    "type": "json",
    "name": "Parse JSON"
  },
  {
    "id": "debug",
    "type": "debug",
    "name": "Show Location"
  }
]
```

### Python Subscriber

```python
import paho.mqtt.client as mqtt
import json

def on_message(client, userdata, message):
    data = json.loads(message.payload)
    print(f"Device {data['device_id']} at {data['coords']['latitude']}, {data['coords']['longitude']}")

client = mqtt.Client()
client.on_message = on_message
client.connect("mqtt.example.com", 1883)
client.subscribe("traccar/+/location")
client.loop_forever()
```

## Security Considerations

- **Use TLS**: Always use port 8883 with TLS encryption for production
- **Strong passwords**: Use strong, unique passwords for MQTT authentication
- **Topic permissions**: Configure broker ACLs to restrict topic access
- **Network security**: Use VPN or private networks when possible

## Support

For issues or questions about MQTT integration, please open an issue on the GitHub repository.
