import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;

class PredictionScreen extends StatefulWidget {
  const PredictionScreen({super.key});

  @override
  State<PredictionScreen> createState() => _PredictionScreenState();
}

class _PredictionScreenState extends State<PredictionScreen> {
  static const String baseUrl = 'http://10.215.81.245:5000';

  bool isLoading = true;
  String? errorMessage;

  Map<String, dynamic> summary = {};
  Map<String, dynamic> qualityDistribution = {};

  List<dynamic> trends = [];
  List<dynamic> locations = [];
  List<dynamic> recommendations = [];

  @override
  void initState() {
    super.initState();
    loadPredictions();
  }

  Future<void> loadPredictions() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/mobile/predictions'))
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('Server returned ${response.statusCode}.');
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (data['success'] != true) {
        throw Exception(data['message'] ?? 'Prediction failed.');
      }

      if (!mounted) return;

      setState(() {
        summary = Map<String, dynamic>.from(data['summary'] ?? {});
        qualityDistribution = Map<String, dynamic>.from(
          data['quality_distribution'] ?? {},
        );

        trends = List<dynamic>.from(data['trends'] ?? []);
        locations = List<dynamic>.from(data['locations'] ?? []);
        recommendations = List<dynamic>.from(data['recommendations'] ?? []);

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

  int number(String key) {
    return (summary[key] as num?)?.toInt() ?? 0;
  }

  Color qualityColor(String quality) {
    switch (quality) {
      case 'Good':
        return Colors.green;
      case 'Fair':
        return Colors.orange;
      case 'Poor':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Color riskColor(String risk) {
    switch (risk) {
      case 'High':
        return Colors.red;
      case 'Medium':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  Widget metricCard(String title, String value, IconData icon, Color color) {
    return SizedBox(
      width: 155,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 10),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(title, style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }

  Widget sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.blue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildOverallQuality() {
    final quality =
        summary['overall_quality']?.toString() ?? 'Insufficient Data';

    final signal = summary['average_signal'];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 27,
              backgroundColor: qualityColor(quality).withValues(alpha: 0.15),
              child: Icon(
                Icons.network_check,
                color: qualityColor(quality),
                size: 30,
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Estimated Network Quality',
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    quality,
                    style: TextStyle(
                      color: qualityColor(quality),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    signal == null
                        ? 'Average signal: unavailable'
                        : 'Average signal: $signal dBm',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildTrendChart() {
    if (trends.isEmpty) {
      return const SizedBox(
        height: 100,
        child: Center(child: Text('Not enough historical trend data.')),
      );
    }

    final spots = <FlSpot>[];

    for (int i = 0; i < trends.length; i++) {
      final item = Map<String, dynamic>.from(trends[i]);
      final count = (item['count'] as num?)?.toDouble() ?? 0;

      spots.add(FlSpot(i.toDouble(), count));
    }

    final maxValue = spots
        .map((item) => item.y)
        .fold<double>(1, (a, b) => a > b ? a : b);

    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: maxValue + 2,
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
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: true, reservedSize: 32),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: trends.length > 7
                    ? (trends.length / 5).ceilToDouble()
                    : 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();

                  if (index < 0 || index >= trends.length) {
                    return const SizedBox.shrink();
                  }

                  final item = Map<String, dynamic>.from(trends[index]);
                  final date = item['date'].toString();

                  return SideTitleWidget(
                    meta: meta,
                    child: Text(
                      date.length >= 10 ? date.substring(5) : date,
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

  Widget buildQualityDistribution() {
    const labels = ['Good', 'Fair', 'Poor', 'Insufficient Data'];

    return Column(
      children: labels.map((label) {
        final count = (qualityDistribution[label] as num?)?.toInt() ?? 0;

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              Expanded(child: Text(label)),
              SizedBox(
                width: 115,
                child: LinearProgressIndicator(
                  value: locations.isEmpty ? 0 : count / locations.length,
                  color: qualityColor(label),
                  minHeight: 9,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 24,
                child: Text(
                  count.toString(),
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget buildLocationPredictions() {
    if (locations.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'No location has enough historical reports for risk analysis yet.',
        ),
      );
    }

    return Column(
      children: locations.map((rawItem) {
        final item = Map<String, dynamic>.from(rawItem);

        final risk = item['risk_level']?.toString() ?? 'Low';
        final quality = item['quality']?.toString() ?? 'Unknown';

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_on, color: Colors.blue),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Approx. ${item['latitude']}, ${item['longitude']}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      risk,
                      style: TextStyle(
                        color: riskColor(risk),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Estimated quality'),
                    Text(
                      quality,
                      style: TextStyle(
                        color: qualityColor(quality),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Risk score'),
                    Text('${item['risk_score']} / 100'),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: ((item['risk_score'] as num?)?.toDouble() ?? 0) / 100,
                  color: riskColor(risk),
                  minHeight: 8,
                ),
                const SizedBox(height: 10),
                Text(
                  '${item['total_reports']} reports in 30 days; '
                  '${item['recent_reports']} in the last 7 days.',
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget buildRecommendations() {
    if (recommendations.isEmpty) {
      return const Text('No recommendations are available.');
    }

    return Column(
      children: recommendations.map((item) {
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.lightbulb_outline, color: Colors.orange),
          title: Text(item.toString()),
        );
      }).toList(),
    );
  }

  Widget buildContent() {
    final trend = summary['trend_direction']?.toString() ?? 'Unknown';

    return RefreshIndicator(
      onRefresh: loadPredictions,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          buildOverallQuality(),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              metricCard(
                'Total Reports',
                number('total_reports').toString(),
                Icons.assignment,
                Colors.blue,
              ),
              metricCard(
                'Last 7 Days',
                number('reports_7_days').toString(),
                Icons.calendar_today,
                Colors.orange,
              ),
              metricCard(
                'Last 30 Days',
                number('reports_30_days').toString(),
                Icons.date_range,
                Colors.purple,
              ),
              metricCard(
                'Next Week Estimate',
                number('estimated_reports_next_week').toString(),
                Icons.trending_up,
                Colors.teal,
              ),
            ],
          ),

          sectionTitle('Historical Problem Trend', Icons.show_chart),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: buildTrendChart(),
            ),
          ),

          Card(
            child: ListTile(
              leading: const Icon(Icons.trending_up, color: Colors.blue),
              title: const Text('Observed trend direction'),
              trailing: Text(
                trend,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),

          sectionTitle('Location Quality Distribution', Icons.pie_chart),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: buildQualityDistribution(),
            ),
          ),

          sectionTitle('Location-Based Risk Prediction', Icons.location_on),
          buildLocationPredictions(),

          sectionTitle('Network Recommendations', Icons.lightbulb),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: buildRecommendations(),
            ),
          ),

          const SizedBox(height: 15),
          const Text(
            'Estimates are based on available crowdsourced reports and '
            'signal readings. They are not verified telecom network '
            'measurements or guaranteed future outcomes.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 25),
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
                    const SizedBox(height: 15),
                    ElevatedButton.icon(
                      onPressed: loadPredictions,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          : buildContent(),
    );
  }
}
