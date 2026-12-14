import 'package:material_ui/material_ui.dart';

import 'services/signal_service.dart';
import 'services/location_service.dart';
import 'services/network_service.dart';
import 'screens/report_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/my_reports_screen.dart';
import 'screens/network_map_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/prediction_screen.dart';
import 'screens/notification_screen.dart';
import 'services/notification_service.dart';
import 'screens/more_screen.dart';

import 'dart:async';

void main() {
  runApp(const EthioNetMonitor());
}

class EthioNetMonitor extends StatelessWidget {
  const EthioNetMonitor({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EthioNet Monitor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFFF4F7FB),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    Timer(const Duration(seconds: 4), () {
      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFBBE5FF), Color(0xFFF5FAFF), Color(0xFF0755B5)],
            stops: [0.0, 0.58, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 2),

              Image.asset(
                'assets/images/ethionet_icon.png',
                width: 155,
                height: 155,
                fit: BoxFit.contain,
              ),

              const SizedBox(height: 22),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0755B5), Color(0xFF1689E8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.blue.withValues(alpha: 0.20),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Welcome to EthioNet!',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Monitor your network. Report problems. Stay connected.',
                            style: TextStyle(color: Colors.white, fontSize: 13),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'A Better Connected Ethiopia',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Image.asset(
                      'assets/images/ethionet_icon.png',
                      width: 75,
                      height: 75,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              const SizedBox(height: 8),

              const Text(
                'Monitor • Report • Stay Connected',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF174477),
                ),
              ),

              const Spacer(flex: 2),

              const CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 3,
              ),

              const SizedBox(height: 15),

              const Text(
                'Connecting to EthioNet...',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const Spacer(),

              const Padding(
                padding: EdgeInsets.only(bottom: 25),
                child: Text(
                  'A Better Connected Ethiopia',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final NetworkService networkService = NetworkService();
  final LocationService locationService = LocationService();
  final SignalService signalService = SignalService();

  int selectedIndex = 0;
  Timer? notificationTimer;
  bool isTesting = false;
  String connectionType = 'Not checked';
  String downloadSpeed = '--';
  String uploadSpeed = '--';
  String latency = '--';
  String testMessage = 'Tap the button to test your network';

  bool isGettingLocation = false;
  String latitude = '--';
  String longitude = '--';
  String locationMessage = 'Location not checked';

  bool isCheckingSignal = false;
  String mobileNetworkType = '--';
  String signalStrength = '--';
  String signalQuality = 'Not checked';
  String signalMessage = 'Tap the button to check mobile signal';

  Future<void> openReportScreen() async {
    final int? dbm = int.tryParse(signalStrength.replaceAll(' dBm', ''));

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportScreen(
          networkType: mobileNetworkType == '--' ? null : mobileNetworkType,
          signalDbm: dbm,
        ),
      ),
    );
  }

  int unreadNotificationCount = 0;

  @override
  void initState() {
    super.initState();

    loadUnreadNotificationCount();

    notificationTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      loadUnreadNotificationCount();
    });
  }

  @override
  void dispose() {
    notificationTimer?.cancel();
    super.dispose();
  }

  Future<void> loadUnreadNotificationCount() async {
    try {
      final count = await NotificationService.getUnreadCount();

      if (!mounted) return;

      setState(() {
        unreadNotificationCount = count;
      });
    } catch (e) {
      debugPrint('Notification count error: $e');
    }
  }

  Future<void> runNetworkTest() async {
    setState(() {
      isTesting = true;
      testMessage = 'Testing your network...';
      connectionType = 'Checking...';
      downloadSpeed = '--';
      uploadSpeed = '--';
      latency = '--';
    });

    try {
      final connection = await networkService.getConnectionType();

      if (connection == 'No connection') {
        throw Exception('No internet connection');
      }

      final latencyResult = await networkService.measureLatency();
      final downloadResult = await networkService.measureDownloadSpeed();
      final uploadResult = await networkService.measureUploadSpeed();

      if (!mounted) return;

      setState(() {
        connectionType = connection;
        latency = '$latencyResult ms';
        downloadSpeed = '$downloadResult Mbps';
        uploadSpeed = '$uploadResult Mbps';
        testMessage = 'Network test completed successfully!';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        connectionType = 'Unavailable';
        testMessage = 'Network test failed. Check your internet connection.';
      });
    } finally {
      if (mounted) {
        setState(() {
          isTesting = false;
        });
      }
    }
  }

  Future<void> getPhoneLocation() async {
    setState(() {
      isGettingLocation = true;
      locationMessage = 'Getting your location...';
    });

    try {
      final position = await locationService.getCurrentLocation();

      if (!mounted) return;

      setState(() {
        latitude = position.latitude.toStringAsFixed(6);
        longitude = position.longitude.toStringAsFixed(6);
        locationMessage = 'Location obtained successfully!';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        locationMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          isGettingLocation = false;
        });
      }
    }
  }

  Future<void> checkMobileSignal() async {
    setState(() {
      isCheckingSignal = true;
      signalMessage = 'Checking mobile signal...';
    });

    try {
      final result = await signalService.getCellSignal();

      if (!mounted) return;

      final rawDbm = result['signalDbm'];

      if (rawDbm is! num) {
        throw Exception('Signal strength is unavailable.');
      }

      final int dbm = rawDbm.toInt();

      setState(() {
        mobileNetworkType = result['networkType']?.toString() ?? 'Unknown';
        signalStrength = '$dbm dBm';
        signalQuality = signalService.getSignalQuality(dbm);
        signalMessage = 'Signal information obtained successfully!';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        signalStrength = '--';
        signalQuality = 'Unavailable';
        signalMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          isCheckingSignal = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String pageTitle = 'EthioNet Monitor';

    if (selectedIndex == 1) {
      pageTitle = 'Network Map';
    } else if (selectedIndex == 2) {
      pageTitle = 'My Reports';
    } else if (selectedIndex == 3) {
      pageTitle = 'My Profile';
    } else if (selectedIndex == 4) {
      pageTitle = 'Network Analytics';
    } else if (selectedIndex == 5) {
      pageTitle = 'Network Predictions';
    } else if (selectedIndex == 6) {
      pageTitle = 'Notifications';
    }

    return Scaffold(
      appBar: AppBar(
        leading: selectedIndex >= 4
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  setState(() {
                    selectedIndex = selectedIndex == 4 || selectedIndex == 5
                        ? 3
                        : 0;
                  });
                },
              )
            : null,
        title: Text(
          pageTitle,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () {
              setState(() {
                selectedIndex = 6;
              });
              loadUnreadNotificationCount();
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_outlined),
                if (unreadNotificationCount > 0)
                  Positioned(
                    right: -7,
                    top: -7,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Text(
                        unreadNotificationCount > 99
                            ? '99+'
                            : '$unreadNotificationCount',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Profile',
            onPressed: () {
              setState(() {
                selectedIndex = 7;
              });
            },
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),

      body: selectedIndex == 0
          ? buildDashboard()
          : selectedIndex == 1
          ? const NetworkMapScreen()
          : selectedIndex == 2
          ? const MyReportsScreen()
          : selectedIndex == 3
          ? MoreScreen(
              onAnalyticsTap: () {
                setState(() => selectedIndex = 4);
              },
              onPredictionTap: () {
                setState(() => selectedIndex = 5);
              },
            )
          : selectedIndex == 4
          ? const AnalyticsScreen()
          : selectedIndex == 5
          ? const PredictionScreen()
          : selectedIndex == 6
          ? NotificationScreen(
              onOpenReports: () {
                setState(() {
                  selectedIndex = 2;
                });
                loadUnreadNotificationCount();
              },
            )
          : selectedIndex == 7
          ? const ProfileScreen()
          : buildComingSoonPage(),

      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex <= 2
            ? selectedIndex
            : selectedIndex >= 3 && selectedIndex <= 5
            ? 3
            : 0,
        onDestinationSelected: (index) {
          setState(() {
            if (index == 3 && selectedIndex == 3) {
              selectedIndex = 0;
            } else {
              selectedIndex = index;
            }
          });
          loadUnreadNotificationCount();
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.report_outlined),
            selectedIcon: Icon(Icons.report),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu),
            selectedIcon: Icon(Icons.menu_open),
            label: 'More',
          ),
        ],
      ),
    );
  }

  Widget buildDashboard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Welcome!',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          const Text(
            'Monitor your mobile network experience.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 20),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF063F91), Color(0xFF0879D9)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.blue.withValues(alpha: 0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'NETWORK STATUS',
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    const Icon(
                      Icons.wifi_tethering,
                      color: Colors.white,
                      size: 28,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Icon(Icons.wifi, color: Colors.white, size: 42),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        connectionType,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        color: Colors.white,
                        size: 17,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Customer network experience monitoring',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'Network Performance',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF173B65),
            ),
          ),
          const SizedBox(height: 12),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.20,
            children: [
              infoCard(Icons.signal_cellular_alt, 'Connection', connectionType),
              infoCard(Icons.download_rounded, 'Download', downloadSpeed),
              infoCard(Icons.upload_rounded, 'Upload', uploadSpeed),
              infoCard(Icons.timer_outlined, 'Latency', latency),
            ],
          ),

          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: isTesting ? null : runNetworkTest,
              icon: isTesting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.network_check),
              label: Text(isTesting ? 'Testing Network...' : 'Test My Network'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              testMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'GPS Location',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF173B65),
            ),
          ),
          const SizedBox(height: 12),

          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.location_on,
                          color: Color(0xFF0879D9),
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Current Location',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Your device GPS coordinates',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F7FC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'LATITUDE',
                          style: TextStyle(
                            color: Colors.blueGrey,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          latitude,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Divider(height: 22),
                        Text(
                          'LONGITUDE',
                          style: TextStyle(
                            color: Colors.blueGrey,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          longitude,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 15),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: isGettingLocation ? null : getPhoneLocation,
                      icon: isGettingLocation
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.my_location),
                      label: Text(
                        isGettingLocation
                            ? 'Getting Location...'
                            : 'Get My Location',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0879D9),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.all(15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    locationMessage,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'Mobile Network Signal',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF173B65),
            ),
          ),
          const SizedBox(height: 12),

          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF063F91), Color(0xFF0879D9)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.cell_tower, color: Colors.white, size: 35),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Mobile Signal Information',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  signalInfoRow('Network Type', mobileNetworkType),
                  const Divider(height: 22),
                  signalInfoRow('Signal Strength', signalStrength),
                  const Divider(height: 22),
                  signalInfoRow('Signal Quality', signalQuality),

                  const SizedBox(height: 18),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: isCheckingSignal ? null : checkMobileSignal,
                      icon: isCheckingSignal
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.cell_tower),
                      label: Text(
                        isCheckingSignal
                            ? 'Checking Signal...'
                            : 'Check Mobile Signal',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0879D9),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.all(15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    signalMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),

                  const SizedBox(height: 15),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: openReportScreen,
                      icon: const Icon(Icons.report_problem),
                      label: const Text('Report Network'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.report_problem,
                        color: Colors.deepOrange,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Network Problems?',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF713B12),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                const Text(
                  'Experiencing slow internet, weak signal, no network, or '
                  'frequent disconnections? Submit a report to help identify '
                  'network problems in your area.',
                  style: TextStyle(
                    color: Color(0xFF795548),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: openReportScreen,
                    icon: const Icon(Icons.add_alert),
                    label: const Text(
                      'Report Network Problem',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepOrange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),

          const Center(
            child: Column(
              children: [
                Text(
                  'EthioNet Monitor',
                  style: TextStyle(
                    color: Color(0xFF173B65),
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Monitor • Report • Stay Connected',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                SizedBox(height: 5),
                Text(
                  'A Better Connected Ethiopia',
                  style: TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          const Center(
            child: Text(
              'EthioNet Monitor',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget buildComingSoonPage() {
    final bool isMap = selectedIndex == 1;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isMap ? Icons.map : Icons.person,
                  color: Colors.blue,
                  size: 60,
                ),
                const SizedBox(height: 16),
                Text(
                  isMap ? 'Network Map' : 'My Profile',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  isMap
                      ? 'The network coverage and problem map will be implemented in the next phase.'
                      : 'Your account information and settings will be implemented in the next phase.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      selectedIndex = selectedIndex == 4 || selectedIndex == 5
                          ? 3
                          : 0;
                    });

                    loadUnreadNotificationCount();
                  },
                  icon: const Icon(Icons.home),
                  label: const Text('Back to Dashboard'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget infoCard(IconData icon, String title, String value) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: const Color(0xFF0879D9), size: 25),
            ),
            const SizedBox(height: 9),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF526579),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF173B65),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget signalInfoRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: Colors.blue,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
