import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';
import 'login_screen.dart';
import 'skills_screen.dart';
import 'projects_screen.dart';
import 'certificates_screen.dart';
import 'learning_progress_screen.dart';
import 'career_goals_screen.dart';
import 'profile_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  static const Color primaryPurple = Color(0xFF7B3FE4);
  static const Color lightPurple = Color(0xFFF3EDFF);

  final AuthService _authService = AuthService();

  int _selectedIndex = 0;
  late final TabController _portfolioController;
  late final TabController _growthController;

  late Future<Map<String, dynamic>> _dashboardFuture;

  @override
  void initState() {
    super.initState();
    _portfolioController = TabController(
      length: 3,
      initialIndex: 1,
      vsync: this,
    );
    _growthController = TabController(length: 2, vsync: this);
    _dashboardFuture = _loadDashboardData();
  }

  @override
  void dispose() {
    _portfolioController.dispose();
    _growthController.dispose();
    super.dispose();
  }

  // Load user information and database totals
  Future<Map<String, dynamic>> _loadDashboardData() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('No user is currently logged in.');
    }

    final profile = await supabase
        .from('profiles')
        .select('full_name')
        .eq('id', user.id)
        .maybeSingle();

    final skills = await supabase
        .from('skills')
        .select('id')
        .eq('user_id', user.id);

    final projects = await supabase
        .from('projects')
        .select('id')
        .eq('user_id', user.id);

    final certificates = await supabase
        .from('certificates')
        .select('id')
        .eq('user_id', user.id);

    final learningActivities = await supabase
        .from('learning_progress')
        .select('id')
        .eq('user_id', user.id);

    final metadataName = user.userMetadata?['full_name'];

    return {
      'name': profile?['full_name'] ?? metadataName ?? 'Student',
      'skills': skills.length,
      'projects': projects.length,
      'certificates': certificates.length,
      'learningProgress': learningActivities.length,
    };
  }

  // Logout
  Future<void> _logout() async {
    try {
      await _authService.logout();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to log out. Please try again.')),
      );
    }
  }

  // Compact progress card
  Widget _statCard({
    required String title,
    required int count,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEAE5F2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: lightPurple,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: primaryPurple, size: 20),
          ),
          const SizedBox(height: 14),
          Text(
            count.toString(),
            style: const TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.bold,
              color: primaryPurple,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(color: Color(0xFF6E6877), fontSize: 13),
          ),
        ],
      ),
    );
  }

  void _openPortfolio(int tab) {
    _portfolioController.index = tab;
    setState(() => _selectedIndex = 1);
  }

  void _openGrowth(int tab) {
    _growthController.index = tab;
    setState(() => _selectedIndex = 2);
  }

  Widget _moduleRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: lightPurple,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: primaryPurple, size: 21),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right, color: Color(0xFF8B8494)),
      onTap: onTap,
    );
  }

  Widget _sectionHeading(
    String title, {
    String? action,
    VoidCallback? onAction,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action)),
      ],
    );
  }

  // Home screen content
  Widget _buildHomeScreen() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _dashboardFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: primaryPurple),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 45),
                  const SizedBox(height: 12),
                  const Text(
                    'Unable to load dashboard data.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _dashboardFuture = _loadDashboardData();
                      });
                    },
                    child: const Text('Try Again'),
                  ),
                ],
              ),
            ),
          );
        }

        final data = snapshot.data!;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'YOUR SKILLSPACE',
                style: TextStyle(
                  color: Color(0xFF777080),
                  fontSize: 11,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'Welcome back, ${data['name']}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 25,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF7540D2), Color(0xFF4D2B91)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'A little progress adds up.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Pick up where you left off and keep building proof of your skills.',
                      style: TextStyle(
                        color: Color(0xFFECE5FA),
                        height: 1.4,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => _openGrowth(0),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0x88FFFFFF)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 19),
                      label: const Text('Continue learning'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              _sectionHeading('Your overview'),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.35,
                children: [
                  _statCard(
                    title: 'Skills',
                    count: data['skills'],
                    icon: Icons.psychology_outlined,
                  ),
                  _statCard(
                    title: 'Projects',
                    count: data['projects'],
                    icon: Icons.folder_open_outlined,
                  ),
                  _statCard(
                    title: 'Certificates',
                    count: data['certificates'],
                    icon: Icons.workspace_premium_outlined,
                  ),
                  _statCard(
                    title: 'Learning plans',
                    count: data['learningProgress'],
                    icon: Icons.trending_up,
                  ),
                ],
              ),

              const SizedBox(height: 24),
              _sectionHeading(
                'Your portfolio',
                action: 'See all',
                onAction: () => _openPortfolio(1),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFEAE5F2)),
                ),
                child: Column(
                  children: [
                    _moduleRow(
                      icon: Icons.psychology_outlined,
                      title: 'Skills',
                      subtitle: '${data['skills']} saved',
                      onTap: () => _openPortfolio(0),
                    ),
                    Divider(height: 1, indent: 68, endIndent: 14),
                    _moduleRow(
                      icon: Icons.folder_open_outlined,
                      title: 'Projects',
                      subtitle: '${data['projects']} saved',
                      onTap: () => _openPortfolio(1),
                    ),
                    Divider(height: 1, indent: 68, endIndent: 14),
                    _moduleRow(
                      icon: Icons.workspace_premium_outlined,
                      title: 'Certificates',
                      subtitle: '${data['certificates']} saved',
                      onTap: () => _openPortfolio(2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPortfolioHub() {
    return Column(
      children: [
        Material(
          color: Colors.white,
          child: TabBar(
            controller: _portfolioController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: primaryPurple,
            unselectedLabelColor: const Color(0xFF777080),
            indicatorColor: primaryPurple,
            tabs: const [
              Tab(text: 'Skills'),
              Tab(text: 'Projects'),
              Tab(text: 'Certificates'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _portfolioController,
            children: const [
              SkillsScreen(showAppBar: false),
              ProjectsScreen(showAppBar: false),
              CertificatesScreen(showAppBar: false),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGrowthHub() {
    return Column(
      children: [
        Material(
          color: Colors.white,
          child: TabBar(
            controller: _growthController,
            labelColor: primaryPurple,
            unselectedLabelColor: const Color(0xFF777080),
            indicatorColor: primaryPurple,
            tabs: const [
              Tab(text: 'Learning'),
              Tab(text: 'Career goals'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _growthController,
            children: const [
              LearningProgressScreen(showAppBar: false),
              CareerGoalsScreen(showAppBar: false),
            ],
          ),
        ),
      ],
    );
  }

  // Select navigation screen
  Widget _getSelectedScreen() {
    switch (_selectedIndex) {
      case 0:
        return _buildHomeScreen();
      case 1:
        return _buildPortfolioHub();
      case 2:
        return _buildGrowthHub();
      case 3:
        return ProfileScreen(onLogout: _logout, showAppBar: false);
      default:
        return _buildHomeScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageTitle = switch (_selectedIndex) {
      0 => 'SkillProof',
      1 => 'Portfolio',
      2 => 'Growth',
      3 => 'Your profile',
      _ => 'SkillProof',
    };

    return Scaffold(
      backgroundColor: const Color(0xFFFAF9FF),

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          pageTitle,
          style: const TextStyle(
            color: Color(0xFF30283A),
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          if (_selectedIndex != 3)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton.filledTonal(
                onPressed: () => setState(() => _selectedIndex = 3),
                style: IconButton.styleFrom(
                  backgroundColor: lightPurple,
                  foregroundColor: primaryPurple,
                ),
                icon: const Icon(Icons.person_outline),
                tooltip: 'Profile',
              ),
            ),
          if (_selectedIndex == 3)
            const Padding(
              padding: EdgeInsets.only(right: 20),
              child: Icon(Icons.verified_user_outlined, color: primaryPurple),
            ),
        ],
      ),

      body: _getSelectedScreen(),

      // Detached pill navigation, following the compact mobile reference.
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 10),
          child: Material(
            color: Colors.white,
            elevation: 10,
            shadowColor: const Color(0x260D0820),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(40),
              side: const BorderSide(color: Color(0xFFC9B9DD), width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: NavigationBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              height: 64,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                setState(() {
                  _selectedIndex = index;
                });
              },
              indicatorColor: lightPurple,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.psychology_outlined),
                  selectedIcon: Icon(Icons.psychology),
                  label: 'Portfolio',
                ),
                NavigationDestination(
                  icon: Icon(Icons.trending_up_outlined),
                  selectedIcon: Icon(Icons.trending_up),
                  label: 'Growth',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'You',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
