import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../services/auth_service.dart';

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  static const String baseUrl = 'http://10.215.81.245:5000';

  bool isLoading = true;
  String? errorMessage;
  List<dynamic> reports = [];

  @override
  void initState() {
    super.initState();
    loadMyReports();
  }

  Future<void> loadMyReports() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });
    }

    try {
      final token = await AuthService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception('Please log in to view your reports.');
      }

      final response = await http
          .get(
            Uri.parse('$baseUrl/api/my-reports'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 20));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        if (!mounted) return;

        setState(() {
          reports = data['reports'] ?? [];
          isLoading = false;
        });
      } else {
        throw Exception(data['message'] ?? 'Unable to retrieve your reports.');
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = e.toString().replaceFirst('Exception: ', '');
        isLoading = false;
      });
    }
  }

  // Report statistics
  int get totalReports => reports.length;

  int get pendingReports => reports.where((r) {
    return (r['status'] ?? '').toString().toLowerCase() == 'pending';
  }).length;

  int get inProgressReports => reports.where((r) {
    return (r['status'] ?? '').toString().toLowerCase() == 'in progress';
  }).length;

  int get resolvedReports => reports.where((r) {
    return (r['status'] ?? '').toString().toLowerCase() == 'resolved';
  }).length;

  String formatDate(dynamic value) {
    if (value == null) return 'Unknown date';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return value.toString();

    return '${date.day}/${date.month}/${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'resolved':
        return Colors.green;
      case 'in progress':
        return Colors.orange;
      default:
        return Colors.blue;
    }
  }

  // Statistics card
  Widget buildStatCard(String title, int count, IconData icon, Color color) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: color, size: 27),
              const SizedBox(height: 8),
              Text(
                count.toString(),
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Visual report progress timeline
  Widget buildTimeline(String status) {
    final normalized = status.toLowerCase();

    final currentStep = normalized == 'resolved'
        ? 2
        : normalized == 'in progress'
        ? 1
        : 0;

    final steps = [
      {'title': 'Pending', 'icon': Icons.pending_actions},
      {'title': 'In Progress', 'icon': Icons.sync},
      {'title': 'Resolved', 'icon': Icons.check_circle_outline},
    ];

    return Column(
      children: [
        Row(
          children: List.generate(steps.length * 2 - 1, (index) {
            if (index.isOdd) {
              final lineIndex = index ~/ 2;

              return Expanded(
                child: Container(
                  height: 3,
                  color: currentStep > lineIndex
                      ? Colors.green
                      : Colors.grey.shade300,
                ),
              );
            }

            final stepIndex = index ~/ 2;
            final completed = stepIndex <= currentStep;

            return Column(
              children: [
                Icon(
                  steps[stepIndex]['icon'] as IconData,
                  color: completed ? Colors.green : Colors.grey,
                  size: 23,
                ),
                const SizedBox(height: 5),
                Text(
                  steps[stepIndex]['title'] as String,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: completed ? FontWeight.bold : FontWeight.normal,
                    color: completed ? Colors.green : Colors.grey,
                  ),
                ),
              ],
            );
          }),
        ),
      ],
    );
  }

  // Report details
  void showReportDetails(Map<String, dynamic> report) {
    final status = report['status']?.toString() ?? 'Pending';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Text(
                  'Report #${report['id']}',
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  report['issue_type']?.toString() ?? 'Network Problem',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 12),

                buildDetailRow(
                  'Status',
                  status,
                  valueColor: statusColor(status),
                ),

                buildDetailRow(
                  'Description',
                  report['description']?.toString() ?? 'Not provided',
                ),

                buildDetailRow('Submitted', formatDate(report['created_at'])),

                const Divider(height: 25),

                const Text(
                  'Network Information',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 10),

                buildDetailRow(
                  'Network Type',
                  report['network_type']?.toString() ?? 'Unavailable',
                ),

                buildDetailRow(
                  'Signal Strength',
                  report['signal_dbm'] == null
                      ? 'Unavailable'
                      : '${report['signal_dbm']} dBm',
                ),

                buildDetailRow(
                  'Latitude',
                  report['latitude']?.toString() ?? 'Unavailable',
                ),

                buildDetailRow(
                  'Longitude',
                  report['longitude']?.toString() ?? 'Unavailable',
                ),

                const Divider(height: 25),

                const Text(
                  'AI Classification',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 10),

                buildDetailRow(
                  'AI Prediction',
                  report['ai_category']?.toString() ?? 'Unavailable',
                ),

                buildDetailRow(
                  'AI Confidence',
                  report['ai_confidence'] == null
                      ? 'Unavailable'
                      : '${report['ai_confidence']}%',
                ),

                buildDetailRow(
                  'Verified Category',
                  report['verified_category']?.toString() ?? 'Not reviewed',
                ),

                buildDetailRow(
                  'Administrator Review',
                  report['ai_review_status']?.toString() ?? 'Pending',
                ),

                buildDetailRow(
                  'Reviewed At',
                  formatDate(report['reviewed_at']),
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    label: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget buildDetailRow(String title, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: valueColor ?? Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Individual report card
  Widget buildReportCard(Map<String, dynamic> report) {
    final status = report['status']?.toString() ?? 'Pending';

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showReportDetails(report),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.report_problem_outlined,
                    color: Colors.blue,
                    size: 28,
                  ),
                  const SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      report['issue_type']?.toString() ?? 'Network Problem',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor(status).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        color: statusColor(status),
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Text(
                report['description']?.toString() ?? 'No description',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.black87),
              ),

              const SizedBox(height: 15),

              const Text(
                'REPORT PROGRESS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 12),

              buildTimeline(status),

              const Divider(height: 25),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Report #${report['id']}',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ),
                  const Icon(
                    Icons.calendar_today,
                    color: Colors.grey,
                    size: 13,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    formatDate(report['created_at']),
                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'AI: ${report['ai_category'] ?? 'Not available'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.blue,
                    size: 14,
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'Details',
                    style: TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Main screen
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: RefreshIndicator(
        onRefresh: loadMyReports,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : errorMessage != null
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 120),
                  const Icon(Icons.error_outline, color: Colors.red, size: 55),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(errorMessage!, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: ElevatedButton.icon(
                      onPressed: loadMyReports,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Your Network Reports',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 5),

                  const Text(
                    'Track and manage your submitted network problems.',
                    style: TextStyle(color: Colors.grey),
                  ),

                  const SizedBox(height: 18),

                  // Statistics
                  const Text(
                    'REPORT STATISTICS',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),

                  const SizedBox(height: 8),

                  Row(
                    children: [
                      buildStatCard(
                        'Total',
                        totalReports,
                        Icons.description,
                        Colors.blue,
                      ),
                      buildStatCard(
                        'Pending',
                        pendingReports,
                        Icons.pending_actions,
                        Colors.orange,
                      ),
                    ],
                  ),

                  Row(
                    children: [
                      buildStatCard(
                        'In Progress',
                        inProgressReports,
                        Icons.sync,
                        Colors.deepOrange,
                      ),
                      buildStatCard(
                        'Resolved',
                        resolvedReports,
                        Icons.check_circle,
                        Colors.green,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'My Reports',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: loadMyReports,
                        icon: const Icon(Icons.refresh, color: Colors.blue),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  if (reports.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 45),
                      child: Column(
                        children: [
                          Icon(
                            Icons.description_outlined,
                            color: Colors.grey,
                            size: 65,
                          ),
                          SizedBox(height: 15),
                          Text(
                            'You have not submitted any reports yet.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey, fontSize: 15),
                          ),
                        ],
                      ),
                    )
                  else
                    ...reports.map(
                      (report) =>
                          buildReportCard(Map<String, dynamic>.from(report)),
                    ),

                  const SizedBox(height: 20),

                  const Center(
                    child: Text(
                      'Pull down to refresh report information.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
