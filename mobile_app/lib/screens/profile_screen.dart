import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? user;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  Future<void> loadProfile() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final profile = await AuthService.getProfile();

      if (!mounted) return;

      setState(() {
        user = profile;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = e.toString().replaceFirst('Exception: ', '');
        loading = false;
      });
    }
  }

  Future<void> openLogin() async {
    final loggedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );

    if (!mounted) return;

    if (loggedIn == true) {
      await loadProfile();
    }
  }

  Future<void> logout() async {
    await AuthService.logout();

    if (!mounted) return;

    setState(() {
      user = null;
      error = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('You have logged out successfully.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            onPressed: loadProfile,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh profile',
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : user != null
          ? buildUserProfile()
          : buildGuestProfile(),
    );
  }

  Widget buildGuestProfile() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.account_circle, size: 100, color: Colors.blue),

            const SizedBox(height: 20),

            const Text(
              'Welcome to EthioNet Monitor',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            Text(
              error ?? 'Please log in to view your profile.',
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 25),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: openLogin,
                child: const Text('Login'),
              ),
            ),

            const SizedBox(height: 10),

            TextButton(
              onPressed: openLogin,
              child: const Text('Create an Account'),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildUserProfile() {
    final fullName = user?['full_name'] ?? 'User';
    final email = user?['email'] ?? '';
    final userId = user?['id']?.toString() ?? '';
    final createdAt = user?['created_at']?.toString() ?? '';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 20),

          const CircleAvatar(
            radius: 55,
            backgroundColor: Colors.blue,
            child: Icon(Icons.person, size: 65, color: Colors.white),
          ),

          const SizedBox(height: 16),

          Text(
            fullName,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 5),

          Text(email, style: const TextStyle(fontSize: 15, color: Colors.grey)),

          const SizedBox(height: 30),

          buildProfileItem(Icons.badge, 'User ID', userId),

          buildProfileItem(Icons.person, 'Full Name', fullName),

          buildProfileItem(Icons.email, 'Email Address', email),

          buildProfileItem(Icons.calendar_today, 'Account Created', createdAt),

          const SizedBox(height: 30),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: logout,
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildProfileItem(IconData icon, String title, String value) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: Colors.blue),
        title: Text(title),
        subtitle: Text(value),
      ),
    );
  }
}
