import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  static const String baseUrl = 'http://10.215.81.245:5000';

  String selectedPeriod = 'daily';
  bool isLoading = true;
  String? errorMessage;

  Map<String, dynamic> summary = {};
  List<dynamic> trends = [];
  List<dynamic> categories = [];
  List<dynamic> networks = [];
  List<dynamic> locations = [];
  List<dynamic> hotspots = [];
  List<dynamic> insights = [];

  int hotspotCount = 0;
  int noiseCount = 0;

  @override
  void initState() {
    super.initState();
    loadAnalytics();
  }

  Future<void> loadAnalytics() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final uri = Uri.parse(
        '$baseUrl/api/mobile/analytics?period=$selectedPeriod',
      );

      final response = await http.get(uri).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Server returned status ${response.statusCode}.');
      }

      final Map<String, dynamic> data =
          jsonDecode(response.body) as Map<String, dynamic>;

      if (data['success'] != true) {
        throw Exception(data['message'] ?? 'Unable to load analytics.');
      }

      if (!mounted) return;

      setState(() {
        summary = Map<String, dynamic>.from(data['summary'] ?? {});
        trends = List<dynamic>.from(data['trends'] ?? []);
        categories = List<dynamic>.from(data['categories'] ?? []);
        networks = List<dynamic>.from(data['networks'] ?? []);
        locations = List<dynamic>.from(data['locations'] ?? []);
        hotspots = List<dynamic>.from(data['hotspots'] ?? []);
        insights = List<dynamic>.from(data['insights'] ?? []);

        hotspotCount = data['hotspot_count'] ?? 0;
        noiseCount = data['noise_count'] ?? 0;

        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  int getNumber(String key) {
    return (summary[key] as num?)?.toInt() ?? 0;
  }

  Color categoryColor(int index) {
    const colors = [
      Colors.blue,
      Colors.orange,
      Colors.red,
      Colors.purple,
      Colors.green,
      Colors.teal,
    ];

    return colors[index % colors.length];
  }

  Widget buildStatCard(String title, int value, IconData icon, Color color) {
    return SizedBox(
      width: 155,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 27),
              const SizedBox(height: 12),
              Text(
                value.toString(),
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildSectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 8),
      child: Row(
        children: [
          Icon(icon, color: Colors.blue.shade700),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget buildTrendChart() {
    if (trends.isEmpty) {
      return const Center(child: Text('No trend data available.'));
    }

    final spots = <FlSpot>[];

    for (int i = 0; i < trends.length; i++) {
      final item = Map<String, dynamic>.from(trends[i]);
      final count = (item['count'] as num?)?.toDouble() ?? 0;

      spots.add(FlSpot(i.toDouble(), count));
    }

    final maxCount = spots
        .map((spot) => spot.y)
        .fold<double>(1, (a, b) => a > b ? a : b);

    return SizedBox(
      height: 240,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: maxCount + 2,
          gridData: FlGridData(show: true),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(enabled: true),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: maxCount > 5 ? null : 1,
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 38,
                interval: trends.length > 7
                    ? (trends.length / 5).ceilToDouble()
                    : 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();

                  if (index < 0 || index >= trends.length) {
                    return const SizedBox.shrink();
                  }

                  final item = Map<String, dynamic>.from(trends[index]);
                  final label = item['date']?.toString() ?? '';

                  return SideTitleWidget(
                    meta: meta,
                    child: Text(
                      label.length > 7
                          ? label.substring(label.length - 5)
                          : label,
                      style: const TextStyle(fontSize: 9),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: Colors.blue,
              barWidth: 3,
              dotData: FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: Colors.blue.withValues(alpha: 0.12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildCategoryChart() {
    if (categories.isEmpty) {
      return const Center(child: Text('No category data available.'));
    }

    final barGroups = <BarChartGroupData>[];

    for (int i = 0; i < categories.length; i++) {
      final item = Map<String, dynamic>.from(categories[i]);
      final count = (item['count'] as num?)?.toDouble() ?? 0;

      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: count,
              color: categoryColor(i),
              width: 22,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
      );
    }

    final maxCount = categories
        .map((item) => (item['count'] as num?)?.toDouble() ?? 0)
        .fold<double>(1, (a, b) => a > b ? a : b);

    return SizedBox(
      height: 260,
      child: BarChart(
        BarChartData(
          maxY: maxCount + 2,
          gridData: FlGridData(show: true),
          borderData: FlBorderData(show: false),
          barGroups: barGroups,
          barTouchData: BarTouchData(enabled: true),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: true, reservedSize: 30),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 45,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();

                  if (index < 0 || index >= categories.length) {
                    return const SizedBox.shrink();
                  }

                  final item = Map<String, dynamic>.from(categories[index]);
                  final label = item['category']?.toString() ?? '';

                  return SideTitleWidget(
                    meta: meta,
                    child: RotatedBox(
                      quarterTurns: 1,
                      child: Text(label, style: const TextStyle(fontSize: 9)),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildNetworkChart() {
    if (networks.isEmpty) {
      return const Center(child: Text('No network data available.'));
    }

    final sections = <PieChartSectionData>[];
    final total = networks.fold<int>(
      0,
      (sum, item) => sum + ((item['count'] as num?)?.toInt() ?? 0),
    );

    for (int i = 0; i < networks.length; i++) {
      final item = Map<String, dynamic>.from(networks[i]);
      final count = (item['count'] as num?)?.toInt() ?? 0;

      sections.add(
        PieChartSectionData(
          value: count.toDouble(),
          title: count.toString(),
          radius: 55,
          color: categoryColor(i),
          titleStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 190,
          child: PieChart(
            PieChartData(
              sections: sections,
              centerSpaceRadius: 35,
              sectionsSpace: 3,
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...List.generate(networks.length, (index) {
          final item = Map<String, dynamic>.from(networks[index]);
          final count = (item['count'] as num?)?.toInt() ?? 0;
          final name = item['network']?.toString() ?? 'Unknown';
          final percentage = total == 0 ? 0 : (count / total * 100).round();

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: categoryColor(index),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(child: Text(name)),
                Text('$count ($percentage%)'),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget buildLocationList() {
    if (locations.isEmpty) {
      return const Text('No location data available.');
    }

    return Column(
      children: locations.map((rawItem) {
        final item = Map<String, dynamic>.from(rawItem);

        final latitude = item['latitude'];
        final longitude = item['longitude'];
        final count = item['count'] ?? 0;

        return ListTile(
          leading: const Icon(Icons.location_on, color: Colors.blue),
          title: Text('Approx. $latitude, $longitude'),
          trailing: Text(
            '$count reports',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      }).toList(),
    );
  }

  Widget buildHotspotSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Detected hotspots',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ),
            Text(
              hotspotCount.toString(),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                'Unclustered reports',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ),
            Text(
              noiseCount.toString(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const Divider(height: 22),
        if (hotspots.isEmpty)
          const Text('No significant hotspot detected.')
        else
          ...hotspots.map((rawItem) {
            final item = Map<String, dynamic>.from(rawItem);

            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.location_searching,
                color: Colors.deepPurple,
              ),
              title: Text(
                'Hotspot ${item['cluster_id']}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Approx. ${item['latitude']}, ${item['longitude']}',
              ),
              trailing: Text(
                '${item['report_count']} reports',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            );
          }),
      ],
    );
  }

  Widget buildInsights() {
    if (insights.isEmpty) {
      return const Text('No insights available yet.');
    }

    return Column(
      children: insights.map((insight) {
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.lightbulb_outline, color: Colors.orange),
          title: Text(insight.toString()),
        );
      }).toList(),
    );
  }

  Widget buildAnalyticsContent() {
    return RefreshIndicator(
      onRefresh: loadAnalytics,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Analytics period',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  DropdownButton<String>(
                    value: selectedPeriod,
                    items: const [
                      DropdownMenuItem(value: 'daily', child: Text('Daily')),
                      DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                      DropdownMenuItem(
                        value: 'monthly',
                        child: Text('Monthly'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;

                      setState(() {
                        selectedPeriod = value;
                      });

                      loadAnalytics();
                    },
                  ),
                ],
              ),
            ),
          ),

          buildSectionTitle('Report Overview', Icons.analytics),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              buildStatCard(
                'Total Reports',
                getNumber('total'),
                Icons.assignment,
                Colors.blue,
              ),
              buildStatCard(
                'Pending',
                getNumber('pending'),
                Icons.pending_actions,
                Colors.orange,
              ),
              buildStatCard(
                'In Progress',
                getNumber('in_progress'),
                Icons.autorenew,
                Colors.purple,
              ),
              buildStatCard(
                'Resolved',
                getNumber('resolved'),
                Icons.check_circle,
                Colors.green,
              ),
            ],
          ),

          buildSectionTitle('Network Problem Trends', Icons.show_chart),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: buildTrendChart(),
            ),
          ),

          buildSectionTitle('Problem Category Distribution', Icons.bar_chart),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: buildCategoryChart(),
            ),
          ),

          buildSectionTitle('Network Technology Distribution', Icons.pie_chart),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: buildNetworkChart(),
            ),
          ),

          buildSectionTitle(
            'Location-Based Problem Distribution',
            Icons.location_on,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: buildLocationList(),
            ),
          ),

          buildSectionTitle('AI Network Hotspot Detection', Icons.radar),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: buildHotspotSection(),
            ),
          ),

          buildSectionTitle('AI Network Insights', Icons.lightbulb),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: buildInsights(),
            ),
          ),

          const SizedBox(height: 25),
          Center(
            child: Text(
              'EthioNet Monitor - Network Quality Analytics',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ),
          const SizedBox(height: 20),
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
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 45,
                    ),
                    const SizedBox(height: 12),
                    Text(errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: loadAnalytics,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : buildAnalyticsContent(),
    );
  }
}
