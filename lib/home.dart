// ignore_for_file: unused_field, deprecated_member_use, avoid_print, empty_catches

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart'
    as classic;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';

// ============================================================================
//                                THEME CONSTANTS
// ============================================================================
const Color kBgColorTop = Color(0xFF0F172A); // Slate 900
const Color kBgColorBottom = Color(0xFF020617); // Slate 950
const Color kCardColor = Color(0xFF1E293B); // Slate 800
const Color kAccentColor = Color(0xFF38BDF8); // Sky 400
const Color kSecondaryColor = Color(0xFF818CF8); // Indigo 400
const Color kSuccessColor = Color(0xFF4ADE80); // Green 400
const Color kWarningColor = Color(0xFFFACC15); // Yellow 400
const Color kErrorColor = Color(0xFFF87171); // Red 400

const TextStyle kTitleStyle = TextStyle(
  color: Colors.white,
  fontSize: 24,
  fontWeight: FontWeight.bold,
  letterSpacing: 0.5,
  fontFamily: 'Roboto', // Fallback
);
const TextStyle kSubtitleStyle = TextStyle(
  color: Colors.white54,
  fontSize: 14,
  letterSpacing: 0.2,
);

// ============================================================================
//                                    MODELS
// ============================================================================
class DeviceItem {
  final bool isBle;
  final ScanResult? bleResult;
  final classic.BluetoothDevice? classicDevice;

  DeviceItem.ble(this.bleResult) : isBle = true, classicDevice = null;
  DeviceItem.classic(this.classicDevice) : isBle = false, bleResult = null;

  String get id =>
      isBle ? bleResult!.device.remoteId.str : classicDevice!.address;

  String get name {
    if (isBle) {
      final advName = bleResult!.advertisementData.localName;
      if (advName.isNotEmpty) return advName;
      final pName = bleResult!.device.platformName;
      if (pName.isNotEmpty) return pName;
      return "BLE Device";
    } else {
      return classicDevice!.name ?? "Classic Device";
    }
  }

  int get rssi => isBle ? bleResult!.rssi : 0;
}

// ============================================================================
//                                  HOME / SCAN PAGE
// ============================================================================
class ModernBleTtsPage extends StatefulWidget {
  const ModernBleTtsPage({super.key});

  @override
  State<ModernBleTtsPage> createState() => _ModernBleTtsPageState();
}

class _ModernBleTtsPageState extends State<ModernBleTtsPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  // ================= STATE =================
  final Map<String, String> _knownDevices = {
    "AA:BB:CC:11:22:33": "My Smart Robot",
    "88:C6:26:00:00:00": "ESP32 Controller",
  };

  // SCANNING
  final List<DeviceItem> _deviceItems = [];
  StreamSubscription? _scanSubscription;
  StreamSubscription<classic.BluetoothDiscoveryResult>?
  _classicDiscoverySubscription;
  StreamSubscription<BluetoothAdapterState>? _adapterStateSub;
  bool _scanning = false;
  bool _isConnecting = false;
  late AnimationController _scannerController;

  // GLOBAL SERVICES
  final FlutterTts _tts = FlutterTts();

  String _getDisplayName(String id, String rawName) {
    if (_knownDevices.containsKey(id)) return _knownDevices[id]!;
    if (id.startsWith("00:1A:7D")) return "Espressif Device ($rawName)";
    if (id.startsWith("B8:27:EB")) return "Raspberry Pi ($rawName)";

    if (rawName.contains("Device")) {
      return "$rawName (${id.substring(0, 5)}..)";
    }
    return rawName;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scannerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
    _init();

    // MONITOR GLOBAL BLUETOOTH STATE
    _adapterStateSub = FlutterBluePlus.adapterState.listen((state) {
      if (state == BluetoothAdapterState.off) {
        _showBluetoothOffDialog();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopScan();
    _adapterStateSub?.cancel();
    _scannerController.dispose();
    super.dispose();
  }

  void _showBluetoothOffDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: kCardColor,
        title: const Text(
          "Bluetooth is Off",
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          "Please turn on Bluetooth to use this app.",
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              // Open settings if possible, or just close dialog check
              if (Platform.isAndroid) await FlutterBluePlus.turnOn();
            },
            child: const Text("Turn On", style: TextStyle(color: kAccentColor)),
          ),
        ],
      ),
    );
  }

  Future<bool> _checkBluetoothOn() async {
    if (FlutterBluePlus.adapterStateNow != BluetoothAdapterState.on) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Bluetooth is currently OFF"),
          backgroundColor: kErrorColor,
        ),
      );
      return false;
    }
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // No global RSSI monitoring needed here anymore, managed by Dashboard
  }

  Future<void> _init() async {
    await _initTts();
    await _requestPermissions();
    _loadBondedDevices();
  }

  Future<void> _initTts() async {
    try {
      if (Platform.isAndroid) await _tts.setEngine("com.google.android.tts");
      await _tts.setLanguage("en-US");
      await _tts.setSpeechRate(0.5);
      await _tts.awaitSpeakCompletion(true);
      if (Platform.isIOS) {
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        ]);
      }
    } catch (e) {}
  }

  Future<void> _requestPermissions() async {
    if (!Platform.isAndroid) return;
    await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();
  }

  Future<void> _loadBondedDevices() async {
    try {
      final bonded = await classic.FlutterBluetoothSerial.instance
          .getBondedDevices();
      setState(() {
        for (final device in bonded) {
          if (!_deviceItems.any((item) => item.id == device.address)) {
            _deviceItems.add(DeviceItem.classic(device));
          }
        }
      });
    } catch (e) {}
  }

  Future<bool> _isAlreadyConnectedToOther(String targetId) async {
    // 1. Check BLE
    for (var d in FlutterBluePlus.connectedDevices) {
      if (d.remoteId.str.toLowerCase() != targetId.toLowerCase()) {
        _showBlockDialog(
          d.platformName.isEmpty ? "Unknown BLE Device" : d.platformName,
        );
        return true;
      }
    }

    // 2. Check Classic
    try {
      List<classic.BluetoothDevice> bonded = await classic
          .FlutterBluetoothSerial
          .instance
          .getBondedDevices();
      for (var d in bonded) {
        if (d.isConnected && d.address != targetId) {
          _showBlockDialog(d.name ?? "Classic Device");
          return true;
        }
      }
    } catch (e) {}

    return false;
  }

  void _showBlockDialog(String deviceName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: kCardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline, color: kWarningColor),
            SizedBox(width: 10),
            Text(
              "Connection Blocked",
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
          ],
        ),
        content: Text(
          "You are already connected to '$deviceName'.\n\nPlease disconnect it first before connecting to a new device.",
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK", style: TextStyle(color: kAccentColor)),
          ),
        ],
      ),
    );
  }

  // ================= SCANIING LOGIC =================
  Future<void> _startScan() async {
    if (!await _checkBluetoothOn()) return; // GUARD
    if (_scanning) return;
    setState(() {
      _deviceItems.clear();
      _scanning = true;
    });
    await _loadBondedDevices();

    try {
      // BLE
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));
      _scanSubscription = FlutterBluePlus.scanResults.listen((results) {
        for (final result in results) {
          if (!_deviceItems.any((d) => d.id == result.device.remoteId.str)) {
            setState(() => _deviceItems.add(DeviceItem.ble(result)));
          }
        }
      });
      // Classic
      _classicDiscoverySubscription = classic.FlutterBluetoothSerial.instance
          .startDiscovery()
          .listen((r) {
            if (!_deviceItems.any((d) => d.id == r.device.address)) {
              setState(() => _deviceItems.add(DeviceItem.classic(r.device)));
            }
          });
    } catch (e) {}

    await Future.delayed(const Duration(seconds: 10));
    _stopScan();
  }

  void _stopScan() {
    FlutterBluePlus.stopScan();
    _scanSubscription?.cancel();
    _classicDiscoverySubscription?.cancel();
    if (mounted) setState(() => _scanning = false);
  }

  // ================= NAVIGATE TO DASHBOARD =================
  Future<void> _connectAndNavigate(DeviceItem item) async {
    // 1. Safety Checks
    if (!await _checkBluetoothOn()) return;

    // Check if SAME device is already connected (Guard)
    // Check if SAME device is already connected (Guard) -> Just Navigate
    if (item.isBle) {
      if (FlutterBluePlus.connectedDevices.any(
        (d) => d.remoteId.str.toLowerCase() == item.id.toLowerCase(),
      )) {
        // ALREADY CONNECTED: SKIP CONNECT, JUST NAVIGATE
        _navigateToDashboard(item);
        return;
      }
    }

    if (await _isAlreadyConnectedToOther(item.id)) return;

    _stopScan();
    setState(() => _isConnecting = true);

    try {
      // 1. ATTEMPT CONNECTION
      if (item.isBle) {
        // BLE
        await item.bleResult!.device.connect(autoConnect: false);
        // VERIFY CONNECTION
        bool isConnected = false;
        try {
          isConnected = FlutterBluePlus.connectedDevices.any(
            (d) => d.remoteId.str.toLowerCase() == item.id.toLowerCase(),
          );
          // Double check with state if list is lagging
          if (!isConnected) {
            var state = await item.bleResult!.device.connectionState.first;
            isConnected = (state == BluetoothConnectionState.connected);
          }
        } catch (e) {}

        if (!isConnected) {
          throw "Connection Success but Verification Failed. Please try again.";
        }
      } else {
        // Classic
        try {
          // Check if SAME device is already connected (Classic Guard)
          // Check if SAME device is already connected (Classic Guard)
          if (item.classicDevice!.isConnected) {
            _navigateToDashboard(item);
            return;
          }

          await classic.FlutterBluetoothSerial.instance.connect(
            item.classicDevice!,
          );

          // VERIFY CONNECTION
          if (!(item.classicDevice!.isConnected)) {
            throw "Connection Verification Failed";
          }
        } catch (e) {
          debugPrint("Classic verified warning: $e");
          rethrow; // Ensure we catch it in the outer block to show error
        }
      }

      // 2. NAVIGATE IF SUCCESS
      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => DashboardPage(
            deviceItem: item,
            tts: _tts,
            displayName: _getDisplayName(item.id, item.name),
          ),
        ),
      );

      // 3. DISCONNECT AFTER RETURN (User pressed back or device disconnect)
      // We ensure cleanup here to be safe
      if (item.isBle) {
        try {
          await item.bleResult!.device.disconnect();
        } catch (e) {}
      }

      _loadBondedDevices();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Connection failed: ${e.toString().split('\n').first}",
            ),
            backgroundColor: kErrorColor,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isConnecting = false);
    }
  }

  Future<void> _navigateToDashboard(DeviceItem item) async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => DashboardPage(
          deviceItem: item,
          tts: _tts,
          displayName: _getDisplayName(item.id, item.name),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: kBgColorBottom,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text("Discovery", style: kTitleStyle),
        systemOverlayStyle: SystemUiOverlayStyle.light,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: _scanning
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: kAccentColor,
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.refresh, color: kAccentColor),
                      onPressed: _startScan,
                    ),
            ),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [kBgColorTop, kBgColorBottom],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header / Status
              if (_scanning)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    "Scanning for nearby devices...",
                    style: kSubtitleStyle.copyWith(color: kAccentColor),
                  ),
                ),

              Expanded(
                child: _deviceItems.isEmpty && !_scanning
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(30),
                              decoration: BoxDecoration(
                                color: kAccentColor.withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.bluetooth_searching,
                                size: 80,
                                color: kAccentColor.withOpacity(0.5),
                              ),
                            ),
                            const SizedBox(height: 30),
                            const Text("No Devices Found", style: kTitleStyle),
                            const SizedBox(height: 10),
                            const Text(
                              "Tap the refresh icon to start scanning",
                              style: kSubtitleStyle,
                            ),
                            const SizedBox(height: 40),
                            ElevatedButton.icon(
                              onPressed: _startScan,
                              icon: const Icon(Icons.search),
                              label: const Text("Start Scanning"),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kAccentColor,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 32,
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _deviceItems.length,
                        separatorBuilder: (c, i) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final item = _deviceItems[index];
                          final isBle = item.isBle;

                          // Check connection status
                          bool isConnected = false;
                          if (isBle) {
                            isConnected = FlutterBluePlus.connectedDevices.any(
                              (d) =>
                                  d.remoteId.str.toLowerCase() ==
                                  item.id.toLowerCase(),
                            );
                          } else {
                            isConnected =
                                item.classicDevice?.isConnected ?? false;
                          }

                          return Container(
                            decoration: BoxDecoration(
                              color: kCardColor,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                              border: Border.all(
                                color: isConnected
                                    ? kSuccessColor.withOpacity(0.3)
                                    : Colors.white.withOpacity(0.05),
                              ),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: (_isConnecting)
                                    ? null
                                    : () => _connectAndNavigate(item),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: isBle
                                              ? kAccentColor.withOpacity(0.1)
                                              : kSecondaryColor.withOpacity(
                                                  0.1,
                                                ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          isBle
                                              ? Icons.bluetooth
                                              : Icons.speaker,
                                          color: isBle
                                              ? kAccentColor
                                              : kSecondaryColor,
                                          size: 24,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _getDisplayName(
                                                item.id,
                                                item.name,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 16,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white
                                                        .withOpacity(0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    isBle ? 'BLE' : 'CLASSIC',
                                                    style: const TextStyle(
                                                      color: Colors.white54,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    item.id,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: Colors.white
                                                          .withOpacity(0.4),
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isConnected)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: kSuccessColor.withOpacity(
                                              0.1,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: kSuccessColor.withOpacity(
                                                0.2,
                                              ),
                                            ),
                                          ),
                                          child: const Text(
                                            "Connected",
                                            style: TextStyle(
                                              color: kSuccessColor,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        )
                                      else
                                        Icon(
                                          Icons.arrow_forward_ios_rounded,
                                          color: Colors.white.withOpacity(0.2),
                                          size: 16,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      // Loading Overlay
      floatingActionButton: _isConnecting ? null : null,
      bottomSheet: _isConnecting
          ? Container(
              color: Colors.black87,
              height: double.infinity,
              width: double.infinity,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: kAccentColor),
                    SizedBox(height: 20),
                    Text(
                      "Connecting...",
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

// ============================================================================
//                               DASHBOARD PAGE
// ============================================================================
class DashboardPage extends StatefulWidget {
  final DeviceItem deviceItem;
  final FlutterTts tts;
  final String displayName;

  const DashboardPage({
    super.key,
    required this.deviceItem,
    required this.tts,
    required this.displayName,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  // Handles
  BluetoothDevice? _bleDevice;
  BluetoothCharacteristic? _writeChar;
  StreamSubscription? _connectionSub;
  StreamSubscription? _adapterStateSub;

  // Data
  int _rssi = 0;
  Timer? _rssiTimer;
  final List<Map<String, String>> _history = [];

  // Voices
  List<dynamic> _voices = [];
  dynamic _selectedVoice;

  final List<String> _quickMessages = [
    "John, medicine time.",
    "Time for your nap.",
    "You are safe.",
    "Sit down and rest.",
    "Don't go outside.",
    "Caregiver is nearby.",
    "Have dinner.",
    "Prepare for sleep.",
    "You forgot wrist band.",
    "Good morning John.",
  ];

  @override
  void initState() {
    super.initState();
    _fetchVoices();
    _initConnection();
  }

  @override
  void dispose() {
    _rssiTimer?.cancel();
    _connectionSub?.cancel();
    _adapterStateSub?.cancel();
    super.dispose();
  }

  Future<void> _fetchVoices() async {
    try {
      var voices = await widget.tts.getVoices;
      setState(() {
        _voices = voices;
      });
    } catch (e) {}
  }

  Future<void> _initConnection() async {
    // Bluetooth Off Listener
    _adapterStateSub = FlutterBluePlus.adapterState.listen((state) {
      if (state == BluetoothAdapterState.off) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Bluetooth turned OFF - Redirecting to Home"),
              backgroundColor: kErrorColor,
            ),
          );
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    });

    // DEVICE IS ALREADY CONNECTED (from Home Page)
    if (widget.deviceItem.isBle) {
      _bleDevice = widget.deviceItem.bleResult!.device;

      // Listen for disconnects
      _connectionSub = _bleDevice!.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Device Disconnected")),
            );
            Navigator.pop(context);
          }
        }
      });

      // Get Characteristics
      try {
        List<BluetoothService> services = await _bleDevice!.discoverServices();
        for (var s in services) {
          for (var c in s.characteristics) {
            if (c.properties.write || c.properties.writeWithoutResponse) {
              _writeChar = c;
            }
          }
        }
        _startRssi();
      } catch (e) {}
    } else {
      // Classic Monitor
      _rssiTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
        if (!mounted) return;
        try {
          bool isConnected =
              widget.deviceItem.classicDevice?.isConnected ?? false;
          if (!isConnected) {
            timer.cancel();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Device Disconnected")),
            );
            Navigator.pop(context);
          }
        } catch (e) {}
      });
    }

    // Announce
    widget.tts.speak("Connected to ${widget.displayName}");
  }

  void _startRssi() {
    _rssiTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (_bleDevice != null) {
        try {
          final r = await _bleDevice!.readRssi();
          if (mounted) setState(() => _rssi = r);
        } catch (e) {}
      }
    });
  }

  Future<void> _sendMessage(String text) async {
    // 1. Speak
    await widget.tts.speak(text);

    // 2. Write
    bool sentData = false;
    if (_writeChar != null) {
      try {
        String safe = text.replaceAll(RegExp(r'[^\x00-\x7F]'), '');
        await _writeChar!.write(safe.codeUnits, withoutResponse: true);
        sentData = true;
      } catch (e) {}
    }

    if (mounted) {
      setState(() {
        _history.insert(0, {
          'text': text,
          'time':
              "${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}",
          'status': sentData ? "Audio+BLE" : "Audio Only",
        });
      });
    }
  }

  void _showVoicePicker() {
    // Open immediately. If empty, the UI will show loading/retry.
    // We trigger a background fetch if needed, but don't block the UI.
    if (_voices.isEmpty) {
      _fetchVoices();
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: kBgColorBottom,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateSheet) {
          return Container(
            padding: const EdgeInsets.all(20),
            height: 400,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Select Voice", style: kTitleStyle),
                    if (_voices.isEmpty)
                      IconButton(
                        icon: const Icon(Icons.refresh, color: kAccentColor),
                        onPressed: () async {
                          await _fetchVoices();
                          setStateSheet(() {});
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: _voices.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircularProgressIndicator(
                                color: kAccentColor,
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                "Fetching voices...",
                                style: TextStyle(color: Colors.white70),
                              ),
                              const SizedBox(height: 10),
                              TextButton(
                                onPressed: () async {
                                  await _fetchVoices();
                                  setStateSheet(() {});
                                },
                                child: const Text(
                                  "Retry / Refresh",
                                  style: TextStyle(color: kAccentColor),
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          itemCount: _voices.length,
                          itemBuilder: (c, i) {
                            // Normalize voice object
                            final v = Map<String, dynamic>.from(
                              _voices[i] as Map? ?? {},
                            );
                            final name = v['name'] as String? ?? "Unknown";

                            return ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Colors.white10,
                                child: Icon(
                                  Icons.record_voice_over,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                              title: Text(
                                _getHumanVoiceName(v),
                                style: const TextStyle(color: Colors.white),
                              ),
                              subtitle: Text(
                                v['locale']?.toString() ?? "Unknown",
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.4),
                                  fontSize: 12,
                                ),
                              ),
                              onTap: () async {
                                try {
                                  final voiceMap = v.map(
                                    (key, value) =>
                                        MapEntry(key, value.toString()),
                                  );
                                  await widget.tts.setVoice(voiceMap);
                                  if (v['locale'] != null) {
                                    await widget.tts.setLanguage(
                                      v['locale'].toString(),
                                    );
                                  }
                                  if (mounted) {
                                    setState(() {
                                      _selectedVoice = v;
                                    });
                                  }
                                  await widget.tts.speak("Voice changed");
                                  if (mounted) Navigator.pop(ctx);
                                } catch (e) {
                                  debugPrint("Err set voice: $e");
                                }
                              },
                              trailing:
                                  (_selectedVoice != null &&
                                      (_selectedVoice as Map)['name'] == name)
                                  ? const Icon(Icons.check, color: kAccentColor)
                                  : null,
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _getHumanVoiceName(dynamic voice) {
    try {
      String name = voice['name']?.toString() ?? "Unknown";
      String locale = voice['locale']?.toString() ?? "";

      // Flag/Region
      String lang = "Voice";
      if (locale.contains("en-US"))
        lang = "🇺🇸 English (US)";
      else if (locale.contains("en-GB"))
        lang = "🇬🇧 English (UK)";
      else if (locale.contains("en-IN"))
        lang = "🇮🇳 English (IN)";
      else if (locale.contains("en-AU"))
        lang = "🇦🇺 English (AU)";
      else if (locale.contains("es-"))
        lang = "🇪🇸 Spanish";
      else if (locale.contains("fr-"))
        lang = "🇫🇷 French";
      else if (locale.contains("de-"))
        lang = "🇩🇪 German";
      else if (locale.contains("hi-"))
        lang = "🇮🇳 Hindi";
      else if (locale.contains("it-"))
        lang = "🇮🇹 Italian";
      else if (locale.contains("ja-"))
        lang = "🇯🇵 Japanese";
      else if (locale.contains("ko-"))
        lang = "🇰🇷 Korean";
      else {
        lang = locale;
      }

      String cleanName = name;
      if (name.contains(":")) cleanName = name.split(":").last;
      cleanName = cleanName
          .replaceAll("en-us-x-", "")
          .replaceAll("en-gb-x-", "")
          .replaceAll("-local", "")
          .replaceAll("-network", " (Net)");
      cleanName = cleanName.replaceAll("_", " ");
      if (cleanName.isNotEmpty)
        cleanName = cleanName[0].toUpperCase() + cleanName.substring(1);

      return "$lang - $cleanName";
    } catch (e) {
      return voice['name']?.toString() ?? "Voice";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBgColorTop,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Container(
            height: constraints.maxHeight,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [kBgColorTop, kBgColorBottom],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Custom Text-Only AppBar
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.displayName,
                                style: kTitleStyle.copyWith(fontSize: 20),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: kSuccessColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      widget.deviceItem.isBle
                                          ? "BLE • RSSI $_rssi"
                                          : "Classic Audio",
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.7),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => _showVoicePicker(),
                              icon: const Icon(
                                Icons.record_voice_over,
                                color: kAccentColor,
                              ),
                              style: IconButton.styleFrom(
                                backgroundColor: kAccentColor.withOpacity(0.1),
                              ),
                              tooltip: "Change Voice",
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(
                                Icons.power_settings_new,
                                color: kErrorColor,
                              ),
                              style: IconButton.styleFrom(
                                backgroundColor: kErrorColor.withOpacity(0.1),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Command Grid - FLexible to take available space
                  Expanded(
                    flex: 3,
                    child: Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.03),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.05),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.grid_view_rounded,
                                color: Colors.white54,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                "QUICK COMMANDS",
                                style: kSubtitleStyle.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Expanded(
                            child: GridView.builder(
                              physics: const BouncingScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: 12,
                                    crossAxisSpacing: 12,
                                    childAspectRatio: 1.6,
                                  ),
                              itemCount: _quickMessages.length,
                              itemBuilder: (ctx, i) =>
                                  _buildCmdBtn(_quickMessages[i]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // History Section - Constrained height or Flexible
                  Container(
                    height: constraints.maxHeight > 600
                        ? 200
                        : 150, // Adaptive height
                    decoration: BoxDecoration(
                      color: kCardColor,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(30),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.4),
                          blurRadius: 20,
                          offset: const Offset(0, -5),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.history,
                                color: Colors.white54,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                "Activity Log",
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                "${_history.length} events",
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.3),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            itemCount: _history.length,
                            separatorBuilder: (_, __) =>
                                const Divider(color: Colors.white10, height: 1),
                            itemBuilder: (ctx, i) {
                              final h = _history[i];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        h['text']!,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          h['time']!,
                                          style: TextStyle(
                                            color: Colors.white.withOpacity(
                                              0.5,
                                            ),
                                            fontSize: 12,
                                          ),
                                        ),
                                        Text(
                                          h['status']!,
                                          style: const TextStyle(
                                            color: kSuccessColor,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCmdBtn(String text) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _sendMessage(text),
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [kCardColor, Colors.white.withOpacity(0.05)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.volume_up_rounded,
                color: kSecondaryColor,
                size: 24,
              ),
              const SizedBox(height: 8),
              Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
