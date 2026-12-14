import 'dart:convert';

import '../services/auth_service.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

class NetworkMapScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigate;

  const NetworkMapScreen({super.key, this.onNavigate});

  @override
  State<NetworkMapScreen> createState() => _NetworkMapScreenState();
}

class _NetworkMapScreenState extends State<NetworkMapScreen> {
  static const String baseUrl = 'http://10.215.81.245:5000';
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();
  final MapController mapController = MapController();
  String selectedStatus = 'All';
  String selectedMapView = 'Community';
  String selectedIssueType = 'All';
  String searchQuery = '';
  bool isTopPanelExpanded = false;
  bool isStatisticsExpanded = false;

  List<Map<String, dynamic>> get filteredReports {
    return reports.where((report) {
      final status = report['status']?.toString().toLowerCase() ?? '';
      final issueType = report['issue_type']?.toString() ?? '';
      final description = report['description']?.toString().toLowerCase() ?? '';
      final reportId = report['id']?.toString() ?? '';

      final query = searchQuery.toLowerCase().trim();

      final matchesStatus =
          selectedStatus == 'All' || status == selectedStatus.toLowerCase();

      final matchesIssueType =
          selectedIssueType == 'All' || issueType == selectedIssueType;

      final matchesSearch =
          query.isEmpty ||
          description.contains(query) ||
          issueType.toLowerCase().contains(query) ||
          reportId.contains(query);

      return matchesStatus && matchesIssueType && matchesSearch;
    }).toList();
  }

  List<Map<String, dynamic>> reports = [];
  List<Map<String, dynamic>> hotspots = [];

  bool isLoading = true;
  bool isRefreshing = false;
  String? errorMessage;

  int noiseCount = 0;
  int totalReports = 0;

  @override
  void initState() {
    super.initState();
    loadMapData();
  }

  Future<void> loadMapData({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        isRefreshing = true;
      });
    } else {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });
    }

    await Future.wait([loadMapReports(), loadHotspots()]);

    if (!mounted) return;

    setState(() {
      isLoading = false;
      isRefreshing = false;
    });
  }

  Future<void> loadMapReports() async {
    try {
      String endpoint = '$baseUrl/api/map-reports';

      Map<String, String> headers = {};

      if (selectedMapView == 'My Reports') {
        final token = await AuthService.getToken();

        if (token == null || token.isEmpty) {
          throw Exception('Please log in to view your reports.');
        }

        endpoint = '$baseUrl/api/my-reports';

        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http
          .get(Uri.parse(endpoint), headers: headers)
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Server error: ${response.statusCode}');
      }

      final data = jsonDecode(response.body);

      if (data['success'] != true) {
        throw Exception(data['message'] ?? 'Unable to load network reports.');
      }

      final List<dynamic> result = data['reports'];

      final loadedReports = result
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;

      setState(() {
        reports = loadedReports;
        errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = e.toString();
      });
    }
  }

  Future<void> loadHotspots() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/mobile/hotspots'))
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Hotspot server error: ${response.statusCode}');
      }

      final data = jsonDecode(response.body);

      if (data['success'] != true) {
        throw Exception('Unable to load AI hotspots.');
      }

      final List<dynamic> result = data['hotspots'];

      final loadedHotspots = result
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;

      setState(() {
        hotspots = loadedHotspots;
        noiseCount = (data['noise_count'] as num?)?.toInt() ?? 0;
        totalReports = (data['total_reports'] as num?)?.toInt() ?? 0;
      });
    } catch (e) {
      debugPrint('Hotspot loading failed: $e');

      if (!mounted) return;

      setState(() {
        hotspots = [];
      });
    }
  }

  Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'resolved':
        return Colors.green;
      case 'in progress':
        return Colors.orange;
      default:
        return Colors.red;
    }
  }

  void showReportDetails(Map<String, dynamic> report) {
    showDialog(
      context: context,
      builder: (context) {
        final status = report['status']?.toString() ?? 'Pending';

        return AlertDialog(
          title: Text(report['issue_type']?.toString() ?? 'Network Problem'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Report ID: ${report['id']}'),
              const SizedBox(height: 8),
              Text('Status: $status'),
              const SizedBox(height: 8),
              Text('Network: ${report['network_type'] ?? 'Unknown'}'),
              const SizedBox(height: 8),
              Text('Signal: ${report['signal_dbm'] ?? 'Unknown'} dBm'),
              const SizedBox(height: 8),
              Text('Latitude: ${report['latitude']}'),
              Text('Longitude: ${report['longitude']}'),
              const SizedBox(height: 8),
              Text('Date: ${report['created_at'] ?? 'Unknown'}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  void showHotspotDetails(Map<String, dynamic> hotspot) {
    final center = hotspot['center'] as Map<String, dynamic>? ?? {};

    final latitude = (center['latitude'] as num?)?.toDouble() ?? 0.0;
    final longitude = (center['longitude'] as num?)?.toDouble() ?? 0.0;

    final reportCount = (hotspot['report_count'] as num?)?.toInt() ?? 0;
    final clusterId = hotspot['cluster_id'] ?? 'Unknown';

    final categories = Map<String, dynamic>.from(
      hotspot['categories'] as Map? ?? {},
    );

    final entries = categories.entries.toList()
      ..sort((a, b) => (b.value as num).compareTo(a.value as num));

    final mostCommon = entries.isNotEmpty ? entries.first.key : 'Not available';

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.auto_awesome, color: Colors.deepPurple),
              SizedBox(width: 8),
              Expanded(child: Text('AI Hotspot Analysis')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Cluster ID: $clusterId'),
                const SizedBox(height: 10),

                Text(
                  'Total Reports: $reportCount',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                Text('Most Common Problem: $mostCommon'),
                const SizedBox(height: 10),

                const Divider(),

                const Text(
                  'Problem Category Breakdown',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),

                if (entries.isEmpty)
                  const Text('No category information available.'),

                ...entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text(entry.key)),
                        Text('${entry.value} reports'),
                      ],
                    ),
                  );
                }),

                const Divider(),

                const Text(
                  'Hotspot Center',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text('Latitude: ${latitude.toStringAsFixed(6)}'),
                Text('Longitude: ${longitude.toStringAsFixed(6)}'),

                const SizedBox(height: 10),
                const Text('Detection Radius: 2 km'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget buildHotspotLayer() {
    return CircleLayer(
      circles: hotspots.map((hotspot) {
        final center = hotspot['center'];

        final latitude = (center['latitude'] as num).toDouble();

        final longitude = (center['longitude'] as num).toDouble();

        return CircleMarker(
          point: LatLng(latitude, longitude),
          radius: 2000,
          useRadiusInMeter: true,
          color: Colors.deepPurple.withValues(alpha: 0.15),
          borderColor: Colors.deepPurple,
          borderStrokeWidth: 2,
        );
      }).toList(),
    );
  }

  Widget buildReportMarkers() {
    return MarkerLayer(
      markers: filteredReports.map((report) {
        final latitude = (report['latitude'] as num).toDouble();

        final longitude = (report['longitude'] as num).toDouble();

        final status = report['status']?.toString() ?? 'Pending';

        return Marker(
          point: LatLng(latitude, longitude),
          width: 45,
          height: 45,
          child: GestureDetector(
            onTap: () => showReportDetails(report),
            child: Icon(
              Icons.location_on,
              color: getStatusColor(status),
              size: 40,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget buildTopCard() {
    const issueTypes = [
      'All',
      'Slow Internet',
      'Weak Network Signal',
      'No Network',
      'Frequent Disconnection',
      'Unable to Make Calls',
    ];

    return Positioned(
      top: 10,
      left: 12,
      right: 12,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Network reports header
              Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.blue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${filteredReports.length} Network Problem Reports',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh map',
                    onPressed: isRefreshing
                        ? null
                        : () => loadMapData(refresh: true),
                    icon: isRefreshing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                  ),
                  IconButton(
                    tooltip: isTopPanelExpanded
                        ? 'Collapse filters'
                        : 'Expand filters',
                    onPressed: () {
                      setState(() {
                        isTopPanelExpanded = !isTopPanelExpanded;
                      });
                    },
                    icon: Icon(
                      isTopPanelExpanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                    ),
                  ),
                ],
              ),

              const Divider(height: 12),

              // Community and My Reports selector
              const Text(
                'Show Reports',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),

              Wrap(
                spacing: 8,
                children: ['Community', 'My Reports'].map((view) {
                  return ChoiceChip(
                    avatar: Icon(
                      view == 'Community' ? Icons.public : Icons.person,
                      size: 18,
                    ),
                    label: Text(view),
                    selected: selectedMapView == view,
                    onSelected: (selected) {
                      if (!selected || selectedMapView == view) return;

                      setState(() {
                        selectedMapView = view;
                        isLoading = true;
                        errorMessage = null;
                      });

                      loadMapReports().then((_) {
                        if (!mounted) return;
                        setState(() {
                          isLoading = false;
                        });
                      });
                    },
                  );
                }).toList(),
              ),

              const Divider(height: 16),

              // AI Hotspots section
              Row(
                children: [
                  const Icon(
                    Icons.auto_awesome,
                    color: Colors.deepPurple,
                    size: 25,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${hotspots.length} AI Hotspots',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Clear filters',
                    onPressed: () {
                      setState(() {
                        selectedStatus = 'All';
                        selectedIssueType = 'All';
                        searchQuery = '';
                      });
                    },
                    icon: const Icon(Icons.filter_alt_off),
                  ),
                  if (hotspots.isNotEmpty)
                    PopupMenuButton<int>(
                      tooltip: 'View hotspot details',
                      icon: const Icon(Icons.analytics_outlined),
                      onSelected: (index) {
                        showHotspotDetails(hotspots[index]);
                      },
                      itemBuilder: (context) {
                        return hotspots.asMap().entries.map((entry) {
                          return PopupMenuItem<int>(
                            value: entry.key,
                            child: Text('Hotspot ${entry.key + 1} Details'),
                          );
                        }).toList();
                      },
                    ),
                ],
              ),

              // Expandable filters
              if (isTopPanelExpanded) ...[
                const Divider(height: 16),

                TextField(
                  onChanged: (value) {
                    setState(() {
                      searchQuery = value;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search reports...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              setState(() {
                                searchQuery = '';
                              });
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                const Text(
                  'Filter by Status',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'Pending', 'In Progress', 'Resolved'].map(
                      (status) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(status),
                            selected: selectedStatus == status,
                            onSelected: (_) {
                              setState(() {
                                selectedStatus = status;
                              });
                            },
                          ),
                        );
                      },
                    ).toList(),
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Filter by Problem Type',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: issueTypes.map((issue) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(issue),
                          selected: selectedIssueType == issue,
                          onSelected: (_) {
                            setState(() {
                              selectedIssueType = issue;
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget buildMapStatistics() {
    final pending = reports
        .where((r) => r['status']?.toString().toLowerCase() == 'pending')
        .length;

    final inProgress = reports
        .where((r) => r['status']?.toString().toLowerCase() == 'in progress')
        .length;

    final resolved = reports
        .where((r) => r['status']?.toString().toLowerCase() == 'resolved')
        .length;

    return Positioned(
      left: 12,
      right: 12,
      bottom: 10,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () {
                  setState(() {
                    isStatisticsExpanded = !isStatisticsExpanded;
                  });
                },
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Network Report Statistics',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Icon(
                      isStatisticsExpanded
                          ? Icons.keyboard_arrow_down
                          : Icons.keyboard_arrow_up,
                    ),
                  ],
                ),
              ),
              if (isStatisticsExpanded) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    statisticItem('Total', reports.length, Colors.blue),
                    statisticItem('Pending', pending, Colors.red),
                    statisticItem('In Progress', inProgress, Colors.orange),
                    statisticItem('Resolved', resolved, Colors.green),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget statisticItem(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 10)),
      ],
    );
  }

  Widget buildHotspotInfoCard() {
    return Positioned(
      top: 82,
      left: 12,
      right: 12,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome, color: Colors.deepPurple),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${hotspots.length} AI Hotspots',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Clear filters',
                onPressed: () {
                  setState(() {
                    selectedStatus = 'All';
                    selectedIssueType = 'All';
                    searchQuery = '';
                  });
                },
                icon: const Icon(Icons.filter_alt_off),
              ),
              if (hotspots.isNotEmpty)
                PopupMenuButton<int>(
                  tooltip: 'View hotspot details',
                  icon: const Icon(Icons.analytics_outlined),
                  onSelected: (index) {
                    showHotspotDetails(hotspots[index]);
                  },
                  itemBuilder: (context) {
                    return hotspots.asMap().entries.map((entry) {
                      return PopupMenuItem<int>(
                        value: entry.key,
                        child: Text('Hotspot ${entry.key + 1} Details'),
                      );
                    }).toList();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildMapControls() {
    return Positioned(
      right: 15,
      bottom: 100,
      child: Column(
        children: [
          FloatingActionButton.small(
            heroTag: 'zoom_in',
            tooltip: 'Zoom in',
            onPressed: () {
              final camera = mapController.camera;
              mapController.move(camera.center, camera.zoom + 1);
            },
            child: const Icon(Icons.add),
          ),

          const SizedBox(height: 8),

          FloatingActionButton.small(
            heroTag: 'zoom_out',
            tooltip: 'Zoom out',
            onPressed: () {
              final camera = mapController.camera;
              mapController.move(camera.center, camera.zoom - 1);
            },
            child: const Icon(Icons.remove),
          ),

          const SizedBox(height: 8),

          FloatingActionButton.small(
            heroTag: 'reset_map',
            tooltip: 'Return to Ethiopia',
            onPressed: () {
              mapController.move(const LatLng(9.0, 39.5), 6.5);
            },
            child: const Icon(Icons.my_location),
          ),
        ],
      ),
    );
  }

  Widget buildLegend() {
    return Positioned(
      bottom: 20,
      left: 12,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              legendItem(Colors.red, 'Pending'),
              legendItem(Colors.orange, 'In Progress'),
              legendItem(Colors.green, 'Resolved'),
              legendItem(Colors.deepPurple, 'AI Hotspot'),
            ],
          ),
        ),
      ),
    );
  }

  Widget legendItem(Color color, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(Icons.circle, color: color, size: 12),
          const SizedBox(width: 7),
          Text(label),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 45),
                    const SizedBox(height: 12),
                    Text(errorMessage!),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => loadMapData(),
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : Stack(
              children: [
                FlutterMap(
                  mapController: mapController,
                  options: const MapOptions(
                    initialCenter: LatLng(9.0, 39.5),
                    initialZoom: 6.5,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.ethionet_monitor',
                    ),

                    buildHotspotLayer(),

                    buildReportMarkers(),
                  ],
                ),

                buildTopCard(),
                //buildHotspotInfoCard(),
                buildLegend(),
                buildMapControls(),
                buildMapStatistics(),
              ],
            ),
    );
  }
}
