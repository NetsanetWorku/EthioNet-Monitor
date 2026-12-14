import 'package:material_ui/material_ui.dart';

class MoreScreen extends StatelessWidget {
  final VoidCallback onAnalyticsTap;
  final VoidCallback onPredictionTap;

  const MoreScreen({
    super.key,
    required this.onAnalyticsTap,
    required this.onPredictionTap,
  });

  void showAboutEthioNet(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 38,
                backgroundColor: Colors.blue,
                child: Icon(Icons.cell_tower, color: Colors.white, size: 42),
              ),
              const SizedBox(height: 16),
              const Text(
                'EthioNet',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue,
                ),
              ),
              const Text(
                'Monitor • Report • Stay Connected',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 18),
              const Text(
                'An AI-powered mobile network monitoring '
                'and problem reporting application designed '
                'to help users report network issues, monitor '
                'network quality, and identify problem areas.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              const Divider(),
              const ListTile(
                dense: true,
                leading: Icon(Icons.person, color: Colors.blue),
                title: Text('Developed by'),
                subtitle: Text(
                  'Netsanet W',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              const ListTile(
                dense: true,
                leading: Icon(Icons.info_outline, color: Colors.blue),
                title: Text('App Version'),
                subtitle: Text('1.0.0'),
              ),
              const SizedBox(height: 8),
              const Text(
                'A Better Connected Ethiopia',
                style: TextStyle(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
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

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'More Features',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Explore additional network monitoring tools.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 20),

        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.analytics)),
            title: const Text(
              'Network Analytics',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text(
              'View network trends, reports and statistics.',
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: onAnalyticsTap,
          ),
        ),

        const SizedBox(height: 12),

        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.psychology)),
            title: const Text(
              'Network Prediction',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text(
              'View network quality estimates and risk analysis.',
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: onPredictionTap,
          ),
        ),

        const SizedBox(height: 12),

        Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.blue,
              child: Icon(Icons.info_outline, color: Colors.white),
            ),
            title: const Text(
              'About EthioNet',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text('App information and developer details.'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => showAboutEthioNet(context),
          ),
        ),
      ],
    );
  }
}
