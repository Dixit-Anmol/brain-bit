import 'dart:async';
import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart'; // For platform check
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:neurosdk2/neurosdk2.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BrainBit2 Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        primarySwatch: Colors.indigo,
        scaffoldBackgroundColor: Colors.grey[50],
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.indigo,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      home: const ScannerScreen(),
    );
  }
}

// =============================================================================
// SCREEN 1: SCANNER
// =============================================================================

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  Scanner? _scanner;
  bool _isScanning = false;
  List<FSensorInfo> _foundDevices = [];
  String _statusMessage = "Ready to scan";

  @override
  void initState() {
    super.initState();
    // macOS permissions are handled by Info.plist, so we only request on mobile
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      _checkMobilePermissions();
    }
  }

  Future<void> _checkMobilePermissions() async {
    await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();
  }

  Future<void> _startScan() async {
    if (_isScanning) return;

    setState(() {
      _foundDevices.clear();
      _isScanning = true;
      _statusMessage = "Scanning...";
    });

    try {
      _scanner = await Scanner.create([
        FSensorFamily.leBrainBit2,
        FSensorFamily.leBrainBitPro,
        FSensorFamily.leBrainBitFlex
      ]);

      _scanner!.sensorsStream.listen((List<FSensorInfo> sensors) {
        if (mounted) {
          setState(() {
            _foundDevices = sensors;
            if (sensors.isNotEmpty) {
              _statusMessage = "Found ${sensors.length} device(s)";
            }
          });
        }
      });

      await _scanner!.start();
      
    } on PlatformException catch (e) {
      _stopScan();
      if (e.message?.contains("103") == true || e.code == "103") {
         _showErrorDialog("Bluetooth Error", 
           "Adapter not found.\n\nMAC USERS: Ensure 'com.apple.security.device.bluetooth' is in your .entitlements file.\n\nMOBILE USERS: Turn on Bluetooth.");
      } else {
         _showErrorDialog("Scan Error", "Code: ${e.code}\nMessage: ${e.message}");
      }
    } catch (e) {
      _stopScan();
      _showErrorDialog("Error", e.toString());
    }
  }

  Future<void> _stopScan() async {
    try {
      await _scanner?.stop();
      _scanner?.dispose();
    } catch (e) {
      debugPrint("Error stopping scan: $e");
    } finally {
      _scanner = null;
      if (mounted) {
        setState(() {
          _isScanning = false;
          _statusMessage = "Scan stopped";
        });
      }
    }
  }

  void _showErrorDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("OK"))],
      ),
    );
  }

  void _onDeviceSelected(FSensorInfo device) {
    _stopScan();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => DeviceGraphScreen(deviceInfo: device)),
    );
  }

  @override
  void dispose() {
    _stopScan();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("BrainBit2 Scanner")),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.indigo.withOpacity(0.1),
            width: double.infinity,
            child: Text(
              _statusMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo),
            ),
          ),
          Expanded(
            child: _foundDevices.isEmpty
                ? const Center(
                    child: Text("No devices found.\nMake sure device is ON.", 
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                  )
                : ListView.builder(
                    itemCount: _foundDevices.length,
                    itemBuilder: (ctx, i) {
                      final dev = _foundDevices[i];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: ListTile(
                          leading: const Icon(Icons.bluetooth_audio, color: Colors.indigo),
                          title: Text(dev.name.isNotEmpty ? dev.name : "Unknown Device"),
                          subtitle: Text(dev.address),
                          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                          onTap: () => _onDeviceSelected(dev),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isScanning ? _stopScan : _startScan,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isScanning ? Colors.redAccent : Colors.indigo,
                ),
                child: Text(_isScanning ? "STOP SCANNING" : "START SCANNING"),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// SCREEN 2: GRAPHS (ADAPTIVE AXES)
// =============================================================================

class DeviceGraphScreen extends StatefulWidget {
  final FSensorInfo deviceInfo;

  const DeviceGraphScreen({super.key, required this.deviceInfo});

  @override
  State<DeviceGraphScreen> createState() => _DeviceGraphScreenState();
}

class _DeviceGraphScreenState extends State<DeviceGraphScreen> {
  BrainBit2? _brainBit;
  String _connState = "Connecting...";
  int _battery = 0;
  bool _isStreaming = false;

  // Chart: 4 Channels
  final List<List<FlSpot>> _graphData = [[], [], [], []];
  double _xCounter = 0;
  
  // Recording
  bool _isRecording = false;
  IOSink? _csvSink;
  int _recordedCount = 0;

  final List<StreamSubscription> _subs = [];

  @override
  void initState() {
    super.initState();
    _connectToSensor();
  }

  Future<void> _connectToSensor() async {
    try {
      Scanner tempScanner = await Scanner.create([
        FSensorFamily.leBrainBit2,
        FSensorFamily.leBrainBitPro,
        FSensorFamily.leBrainBitFlex
      ]);
      Sensor? sensor = await tempScanner.createSensor(widget.deviceInfo);
      tempScanner.dispose();

      if (sensor == null) {
        setState(() => _connState = "Failed to create sensor");
        return;
      }

      _brainBit = sensor as BrainBit2;

      _subs.add(_brainBit!.sensorStateStream.listen((state) {
        if (!mounted) return;
        setState(() => _connState = state.toString().split('.').last);
      }));

      _subs.add(_brainBit!.batteryPowerStream.listen((val) {
        if (!mounted) return;
        setState(() => _battery = val);
      }));

      _subs.add(_brainBit!.signalDataStream.listen(_handleSignalData));

      await _brainBit!.connect();
      
      // CONFIGURATION
      await Future.delayed(const Duration(milliseconds: 1000));
      try {
        await _brainBit!.amplifierParam.set(BrainBit2AmplifierParam(
          chGain: [FSensorGain.gain3, FSensorGain.gain3, FSensorGain.gain3, FSensorGain.gain3],
          chSignalMode: [
            FBrainBit2ChannelMode.chModeNormal, 
            FBrainBit2ChannelMode.chModeNormal, 
            FBrainBit2ChannelMode.chModeNormal, 
            FBrainBit2ChannelMode.chModeNormal
          ],
          chResistUse: [true, true, true, true], 
          current: FGenCurrent.genCurr6nA, 
        ));
      } catch (e) {
        debugPrint("Config Warning: $e");
      }

    } catch (e) {
      if (mounted) setState(() => _connState = "Error: $e");
    }
  }

  void _handleSignalData(List<SignalChannelsData> data) {
    if (data.isEmpty) return;

    for (var packet in data) {
      for (int i = 0; i < packet.samples.length; i++) {
        if (i >= 4) break;
        _graphData[i].add(FlSpot(_xCounter, packet.samples[i]));
        
        // BUFFER LIMIT: This controls the "Sliding Window" width
        // If you want to see more data, increase 150 to 250 or 500.
        if (_graphData[i].length > 150) {
          _graphData[i].removeAt(0);
        }
      }
      _xCounter++;
      if (_isRecording) _writeToCsv(packet);
    }
    if (mounted) setState(() {});
  }

  void _writeToCsv(SignalChannelsData packet) {
    if (_csvSink == null) return;
    
    final now = DateTime.now().millisecondsSinceEpoch;
    final sb = StringBuffer();
    sb.write(now);
    for (var sample in packet.samples) {
      sb.write(",$sample");
    }
    _csvSink!.writeln(sb.toString());
    _recordedCount++;
  }

  Future<void> _toggleStream() async {
    if (_brainBit == null) return;
    try {
      if (_isStreaming) {
        await _brainBit!.execute(FSensorCommand.stopSignal);
      } else {
        for (var list in _graphData) list.clear();
        await _brainBit!.execute(FSensorCommand.startSignal);
      }
      setState(() => _isStreaming = !_isStreaming);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  Future<void> _toggleRecord() async {
    if (_isRecording) {
      await _csvSink?.flush();
      await _csvSink?.close();
      _csvSink = null;
      setState(() => _isRecording = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Saved $_recordedCount samples!"),
          backgroundColor: Colors.green,
        ));
      }
    } else {
      final dir = await getApplicationDocumentsDirectory();
      final filename = "brainbit_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.csv";
      final path = "${dir.path}/$filename";
      final file = File(path);
      
      _csvSink = file.openWrite();
      _csvSink!.writeln("Timestamp_ms,Ch1,Ch2,Ch3,Ch4");
      
      setState(() {
        _isRecording = true;
        _recordedCount = 0;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("Recording to $path"),
        ));
      }
    }
  }

  @override
  void dispose() {
    for (var s in _subs) s.cancel();
    _brainBit?.disconnect();
    _brainBit?.dispose();
    _csvSink?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isConnected = _connState != "disconnected" && _connState != "Failed to create sensor";

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.deviceInfo.name),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Text("$_battery%", style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
      body: Column(
        children: [
          Container(
            color: _connState == "inRange" ? Colors.green[100] : Colors.amber[100],
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text("Status: $_connState  |  REC: ${_isRecording ? 'ON ($_recordedCount)' : 'OFF'}", 
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          
          Expanded(
            child: ListView.builder(
              itemCount: 4,
              itemBuilder: (context, index) {
                return SizedBox(
                  height: 120,
                  child: Card(
                    color: Colors.black87,
                    margin: const EdgeInsets.all(4),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Row(
                        children: [
                          RotatedBox(
                            quarterTurns: 3, 
                            child: Text("CH ${index + 1}", style: const TextStyle(color: Colors.white70, fontSize: 10))
                          ),
                          Expanded(
                            child: LineChart(
                              LineChartData(
                                gridData: const FlGridData(show: false),
                                titlesData: const FlTitlesData(show: false),
                                borderData: FlBorderData(show: false),
                                lineTouchData: const LineTouchData(enabled: false),
                                // --- ADAPTIVE LOGIC ---
                                // By removing minX/maxX, the chart auto-fits the X range (0 to 150)
                                // By removing minY/maxY, the chart auto-scales voltage (e.g., 20uV or 2000uV)
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: _graphData[index],
                                    isCurved: false,
                                    color: Colors.greenAccent,
                                    barWidth: 1.5,
                                    dotData: const FlDotData(show: false),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    icon: Icon(_isStreaming ? Icons.stop : Icons.play_arrow),
                    label: Text(_isStreaming ? "STOP STREAM" : "START STREAM"),
                    onPressed: isConnected ? _toggleStream : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isStreaming ? Colors.orange : Colors.indigo,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.fiber_manual_record),
                    label: Text(_isRecording ? "STOP REC" : "RECORD"),
                    onPressed: _isStreaming ? _toggleRecord : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isRecording ? Colors.red : Colors.grey[700],
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}