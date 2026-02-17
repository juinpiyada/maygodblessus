import 'dart:math' as math;
import 'dart:convert'; // Needed for JSON processing
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http; // Needed for API calls

// Import your other pages here
import 'StudentDashboardPages/student_assignments_page.dart';
import 'StudentDashboardPages/student_attendance_page.dart';
import 'StudentDashboardPages/student_notices_page.dart';
import 'StudentDashboardPages/student_profile_page.dart';
import 'StudentDashboardPages/student_results_page.dart';
import 'StudentDashboardPages/student_routine_page.dart';
import 'StudentDashboardPages/student_settings_page.dart';
import 'StudentDashboardPages/student_subjects_page.dart';
import 'login_page.dart';

void main() {
  runApp(const PrimeApp());
}

class PrimeApp extends StatelessWidget {
  const PrimeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Prime Student Portal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2563EB),
        scaffoldBackgroundColor: const Color(0xFFF7F7FB),
      ),
      home: const StudentDashboardScreen(
        username: "Student User",
        roleDescription: "Computer Science",
      ),
    );
  }
}

class StudentDashboardScreen extends StatefulWidget {
  final String username;
  final String roleDescription;

  const StudentDashboardScreen({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen>
    with TickerProviderStateMixin {
  // Main page animations
  late final AnimationController _controller;
  late final Animation<double> _fadeHeader;
  late final Animation<double> _fadeCards;
  late final Animation<Offset> _slideHeader;
  late final Animation<Offset> _slideCards;

  // Menu animation
  late final AnimationController _menuController;
  late final Animation<Offset> _menuSlide;
  bool _isMenuOpen = false;

  // Skeleton shimmer
  late final AnimationController _shimmerCtrl;
  late final Animation<double> _shimmerAnim;

  // UI state
  bool _loading = false;
  String? _error;

  // ----- Student snapshot -----
  int _subjects = 6;
  int _todayClasses = 4;
  int _feesDue = 3500;
  int _notices = 3;
  int _results = 2;
  int _assignments = 5;
  double _attendancePct = 92;
  int _present = 22;
  int _absent = 2;
  String _nextClassTime = "11:30 AM";
  int _feeDueInDays = 10;

  @override
  void initState() {
    super.initState();

    // -------- MAIN PAGE ANIMATION --------
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fadeHeader = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
    );

    _fadeCards = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
    );

    _slideHeader = Tween<Offset>(
      begin: const Offset(0, -0.04),
      end: Offset.zero,
    ).animate(_fadeHeader);

    _slideCards = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(_fadeCards);

    _controller.forward();

    // -------- MENU ANIMATION --------
    _menuController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _menuSlide = Tween<Offset>(begin: const Offset(-1.0, 0.0), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _menuController, curve: Curves.easeOutCubic),
        );

    // -------- SHIMMER --------
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _shimmerAnim = CurvedAnimation(
      parent: _shimmerCtrl,
      curve: Curves.easeInOut,
    );
    _shimmerCtrl.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    _menuController.dispose();
    _shimmerCtrl.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    setState(() {
      _isMenuOpen = !_isMenuOpen;
      if (_isMenuOpen) {
        _menuController.forward();
      } else {
        _menuController.reverse();
      }
    });
  }

  Future<void> _logout() async {
    if (_isMenuOpen) _toggleMenu();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth');
    await prefs.remove('sessionUser');
    await prefs.remove('student_id'); // Clear scanner login too

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  void _openFromMenu(Widget page) {
    if (_isMenuOpen) _toggleMenu();
    Future.delayed(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    });
  }

  Future<void> _refreshSnapshot() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    // Simulate refresh. Replace with API calls later.
    await Future.delayed(const Duration(milliseconds: 700));

    if (!mounted) return;
    setState(() {
      _loading = false;
    });
  }

  // ===================== UI BUILDERS =====================
  Widget _skeletonBox({double? w, double? h, BorderRadius? br}) {
    return FadeTransition(
      opacity: _shimmerAnim,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: br ?? BorderRadius.circular(14),
        ),
      ),
    );
  }

  Widget _statSkeleton() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _skeletonBox(w: 42, h: 42, br: BorderRadius.circular(999)),
              const Spacer(),
              _skeletonBox(w: 22, h: 10, br: BorderRadius.circular(999)),
            ],
          ),
          const SizedBox(height: 10),
          _skeletonBox(w: 90, h: 10),
          const SizedBox(height: 8),
          _skeletonBox(w: 70, h: 16),
          const SizedBox(height: 8),
          _skeletonBox(w: 120, h: 10),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    VoidCallback? onTap,
  }) {
    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const Spacer(),
              Icon(
                Icons.more_horiz_rounded,
                color: Colors.grey.shade400,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.black54,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
        ],
      ),
    );

    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: card,
    );
  }

  // ===== Menu UI =====
  Widget _menuHeader() {
    const primary = Color(0xFF2563EB);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openFromMenu(
        StudentProfilePage(
          username: widget.username,
          roleDescription: widget.roleDescription,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: primary.withOpacity(0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: primary.withOpacity(0.18)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.person_pin_rounded, color: primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.roleDescription,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade600),
          ],
        ),
      ),
    );
  }

  Widget _menuItem({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
    String? subtitle,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withOpacity(0.18)),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade500),
          ],
        ),
      ),
    );
  }

  Widget _menuSection({
    required IconData icon,
    required String title,
    required Color color,
    required List<Widget> children,
    bool initiallyExpanded = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          leading: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.18)),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: color),
          ),
          title: Text(
            title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
          ),
          subtitle: Text(
            'Tap to expand',
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w600,
            ),
          ),
          children: children,
        ),
      ),
    );
  }

  // ===== Analytics pie =====
  List<_PieSlice> _buildStudentSlices() {
    const palette = [Color(0xFF2563EB), Color(0xFF7C3AED), Color(0xFF22C55E)];
    return [
      _PieSlice(
        label: 'Assignments',
        value: _assignments.toDouble(),
        color: palette[0],
      ),
      _PieSlice(
        label: 'Notices',
        value: _notices.toDouble(),
        color: palette[1],
      ),
      _PieSlice(
        label: 'Results',
        value: _results.toDouble(),
        color: palette[2],
      ),
    ];
  }

  Widget _pieCard({
    required String title,
    required String subtitle,
    required List<_PieSlice> slices,
  }) {
    final total = slices.fold<double>(0, (s, p) => s + p.value);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 150,
                height: 150,
                child: _PieChart(
                  slices: slices,
                  holeRadiusFactor: 0.62,
                  centerTextTop: total == 0 ? '0' : total.toInt().toString(),
                  centerTextBottom: 'Total',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: slices.map((s) {
                    final pct = total <= 0 ? 0 : ((s.value / total) * 100);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: s.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${s.value.toInt()}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${pct.toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2563EB);
    final slices = _buildStudentSlices();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          _openFromMenu(
            PrimeQRScannerPage(
              username: widget.username,
              roleDescription: widget.roleDescription,
            ),
          );
        },
        icon: const Icon(Icons.qr_code_scanner_rounded),
        label: const Text("Scan QR"),
        backgroundColor: primaryColor,
      ),
      body: SafeArea(
        child: Stack(
          children: [
            // ================= MAIN CONTENT =================
            Column(
              children: [
                // ---------- HEADER ----------
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: SlideTransition(
                    position: _slideHeader,
                    child: FadeTransition(
                      opacity: _fadeHeader,
                      child: Row(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: _toggleMenu,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: AnimatedIcon(
                                icon: AnimatedIcons.menu_close,
                                progress: _menuController,
                                size: 22,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF2563EB), Color(0xFF22C55E)],
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'C1',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome, Student',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                Text(
                                  widget.username,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: _loading ? null : _refreshSnapshot,
                            icon: const Icon(Icons.refresh_rounded),
                            tooltip: 'Refresh',
                          ),
                          IconButton(
                            onPressed: _logout,
                            icon: const Icon(Icons.logout_rounded),
                            tooltip: 'Logout',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // ---------- ROLE TAG ----------
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FadeTransition(
                      opacity: _fadeHeader,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.verified_user_rounded,
                              size: 16,
                              color: primaryColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              widget.roleDescription,
                              style: const TextStyle(
                                fontSize: 11,
                                color: primaryColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // ============== BODY ==============
                Expanded(
                  child: SlideTransition(
                    position: _slideCards,
                    child: FadeTransition(
                      opacity: _fadeCards,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'Student Overview',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Spacer(),
                                if (_loading)
                                  const Row(
                                    children: [
                                      SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Loading...',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            if (_error != null) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.red.withOpacity(0.25),
                                  ),
                                ),
                                child: Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: Colors.redAccent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // Row 1
                            Row(
                              children: [
                                Expanded(
                                  child: _loading
                                      ? _statSkeleton()
                                      : _buildStatCard(
                                          icon: Icons.fact_check_rounded,
                                          title: 'Attendance (This Month)',
                                          value:
                                              '${_attendancePct.toStringAsFixed(0)}%',
                                          subtitle:
                                              'Present: $_present · Absent: $_absent',
                                          color: const Color(0xFF22C55E),
                                          onTap: () => _openFromMenu(
                                            StudentAttendancePage(
                                              username: widget.username,
                                              roleDescription:
                                                  widget.roleDescription,
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _loading
                                      ? _statSkeleton()
                                      : _buildStatCard(
                                          icon: Icons.menu_book_rounded,
                                          title: 'Subjects',
                                          value: '$_subjects',
                                          subtitle: 'Current semester',
                                          color: const Color(0xFF2563EB),
                                          onTap: () => _openFromMenu(
                                            StudentSubjectsPage(
                                              username: widget.username,
                                              roleDescription:
                                                  widget.roleDescription,
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Row 2
                            Row(
                              children: [
                                Expanded(
                                  child: _loading
                                      ? _statSkeleton()
                                      : _buildStatCard(
                                          icon: Icons.schedule_rounded,
                                          title: 'Today\'s Classes',
                                          value: '$_todayClasses',
                                          subtitle: 'Next: $_nextClassTime',
                                          color: const Color(0xFF7C3AED),
                                          onTap: () => _openFromMenu(
                                            StudentRoutinePage(
                                              username: widget.username,
                                              roleDescription:
                                                  widget.roleDescription,
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _loading
                                      ? _statSkeleton()
                                      : _buildStatCard(
                                          icon: Icons.payments_rounded,
                                          title: 'Fees Due',
                                          value: '₹ $_feesDue',
                                          subtitle:
                                              'Due in $_feeDueInDays days',
                                          color: const Color(0xFFF97316),
                                          onTap: () => _openFromMenu(
                                            const _PlaceholderPage(
                                              title: 'Fee Invoices',
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Row 3
                            Row(
                              children: [
                                Expanded(
                                  child: _loading
                                      ? _statSkeleton()
                                      : _buildStatCard(
                                          icon: Icons.campaign_rounded,
                                          title: 'Notices',
                                          value: '$_notices',
                                          subtitle: 'Latest updates',
                                          color: const Color(0xFF6366F1),
                                          onTap: () => _openFromMenu(
                                            StudentNoticesPage(
                                              username: widget.username,
                                              roleDescription:
                                                  widget.roleDescription,
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _loading
                                      ? _statSkeleton()
                                      : _buildStatCard(
                                          icon: Icons.assessment_rounded,
                                          title: 'Results',
                                          value: '$_results',
                                          subtitle: 'Available reports',
                                          color: const Color(0xFF0EA5E9),
                                          onTap: () => _openFromMenu(
                                            StudentResultsPage(
                                              username: widget.username,
                                              roleDescription:
                                                  widget.roleDescription,
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 18),

                            Text(
                              'Analytics',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.grey.shade900,
                              ),
                            ),
                            const SizedBox(height: 10),

                            _loading
                                ? Container(
                                    height: 180,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: Colors.grey.shade200,
                                      ),
                                    ),
                                  )
                                : _pieCard(
                                    title: 'Activity Mix',
                                    subtitle: 'Assignments / Notices / Results',
                                    slices: slices,
                                  ),

                            const SizedBox(height: 18),

                            const Text(
                              'Quick Actions',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),

                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                _QuickActionChip(
                                  icon: Icons.person_rounded,
                                  label: 'My Profile',
                                  color: const Color(0xFF2563EB),
                                  onTap: () => _openFromMenu(
                                    StudentProfilePage(
                                      username: widget.username,
                                      roleDescription: widget.roleDescription,
                                    ),
                                  ),
                                ),
                                _QuickActionChip(
                                  icon: Icons.calendar_month_rounded,
                                  label: 'Routine',
                                  color: const Color(0xFF7C3AED),
                                  onTap: () => _openFromMenu(
                                    StudentRoutinePage(
                                      username: widget.username,
                                      roleDescription: widget.roleDescription,
                                    ),
                                  ),
                                ),
                                _QuickActionChip(
                                  icon: Icons.fact_check_rounded,
                                  label: 'Attendance',
                                  color: const Color(0xFF16A34A),
                                  onTap: () => _openFromMenu(
                                    StudentAttendancePage(
                                      username: widget.username,
                                      roleDescription: widget.roleDescription,
                                    ),
                                  ),
                                ),
                                // ✅ PRIME QR SCANNER ACTION
                                _QuickActionChip(
                                  icon: Icons.qr_code_scanner_rounded,
                                  label: 'Scan QR',
                                  color: const Color(0xFF0EA5E9),
                                  onTap: () => _openFromMenu(
                                    PrimeQRScannerPage(
                                      username: widget.username,
                                      roleDescription: widget.roleDescription,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 24),

                            Text(
                              'Recent Activity',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.grey.shade900,
                              ),
                            ),
                            const SizedBox(height: 10),

                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              padding: const EdgeInsets.all(14),
                              child: const Column(
                                children: [
                                  _ActivityRow(
                                    icon: Icons.campaign_rounded,
                                    title: 'New notice published',
                                    subtitle:
                                        'Internal exam schedule · 10 min ago',
                                  ),
                                  Divider(height: 16),
                                  _ActivityRow(
                                    icon: Icons.menu_book_rounded,
                                    title: 'Assignment added',
                                    subtitle: 'DBMS · Due in 3 days',
                                  ),
                                  Divider(height: 16),
                                  _ActivityRow(
                                    icon: Icons.payments_rounded,
                                    title: 'Fee invoice generated',
                                    subtitle: 'Semester fee · 1 hour ago',
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 32),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // ================= SLIDE MENU =================
            if (_isMenuOpen) ...[
              GestureDetector(
                onTap: _toggleMenu,
                child: Container(color: Colors.black.withOpacity(0.25)),
              ),
              SlideTransition(
                position: _menuSlide,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: MediaQuery.of(context).size.width * 0.78,
                    height: double.infinity,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        topRight: Radius.circular(24),
                        bottomRight: Radius.circular(24),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.dashboard_rounded,
                              size: 22,
                              color: Color(0xFF2563EB),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Student Menu',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: _toggleMenu,
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        _menuHeader(),
                        const SizedBox(height: 12),

                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              children: [
                                _menuItem(
                                  icon: Icons.home_rounded,
                                  title: 'Dashboard',
                                  subtitle: 'Overview & analytics',
                                  color: const Color(0xFF2563EB),
                                  onTap: _toggleMenu,
                                ),

                                _menuSection(
                                  icon: Icons.school_rounded,
                                  title: 'Academics',
                                  color: const Color(0xFFF97316),
                                  initiallyExpanded: true,
                                  children: [
                                    _menuItem(
                                      icon: Icons.calendar_month_rounded,
                                      title: 'Routine',
                                      subtitle: 'today & weekly schedule',
                                      color: const Color(0xFF7C3AED),
                                      onTap: () => _openFromMenu(
                                        StudentRoutinePage(
                                          username: widget.username,
                                          roleDescription:
                                              widget.roleDescription,
                                        ),
                                      ),
                                    ),
                                    _menuItem(
                                      icon: Icons.menu_book_rounded,
                                      title: 'Subjects',
                                      subtitle: 'semester subjects',
                                      color: const Color(0xFF2563EB),
                                      onTap: () => _openFromMenu(
                                        StudentSubjectsPage(
                                          username: widget.username,
                                          roleDescription:
                                              widget.roleDescription,
                                        ),
                                      ),
                                    ),
                                    _menuItem(
                                      icon: Icons.assignment_rounded,
                                      title: 'Assignments',
                                      subtitle: 'pending: $_assignments',
                                      color: const Color(0xFF0EA5E9),
                                      onTap: () => _openFromMenu(
                                        StudentAssignmentsPage(
                                          username: widget.username,
                                          roleDescription:
                                              widget.roleDescription,
                                        ),
                                      ),
                                    ),
                                    _menuItem(
                                      icon: Icons.assessment_rounded,
                                      title: 'Results',
                                      subtitle: 'reports: $_results',
                                      color: const Color(0xFF22C55E),
                                      onTap: () => _openFromMenu(
                                        StudentResultsPage(
                                          username: widget.username,
                                          roleDescription:
                                              widget.roleDescription,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                _menuSection(
                                  icon: Icons.fact_check_rounded,
                                  title: 'Attendance',
                                  color: const Color(0xFF16A34A),
                                  children: [
                                    _menuItem(
                                      icon: Icons.fact_check_rounded,
                                      title: 'My Attendance',
                                      subtitle:
                                          '${_attendancePct.toStringAsFixed(0)}% this month',
                                      color: const Color(0xFF16A34A),
                                      onTap: () => _openFromMenu(
                                        StudentAttendancePage(
                                          username: widget.username,
                                          roleDescription:
                                              widget.roleDescription,
                                        ),
                                      ),
                                    ),
                                    // ✅ PRIME QR SCANNER IN MENU
                                    _menuItem(
                                      icon: Icons.qr_code_scanner_rounded,
                                      title: 'Prime QR Scanner',
                                      subtitle: 'scan to mark attendance',
                                      color: const Color(0xFF0EA5E9),
                                      onTap: () => _openFromMenu(
                                        PrimeQRScannerPage(
                                          username: widget.username,
                                          roleDescription:
                                              widget.roleDescription,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                _menuSection(
                                  icon: Icons.campaign_rounded,
                                  title: 'Communication',
                                  color: const Color(0xFF6366F1),
                                  children: [
                                    _menuItem(
                                      icon: Icons.campaign_rounded,
                                      title: 'Notices',
                                      subtitle: 'latest: $_notices',
                                      color: const Color(0xFF6366F1),
                                      onTap: () => _openFromMenu(
                                        StudentNoticesPage(
                                          username: widget.username,
                                          roleDescription:
                                              widget.roleDescription,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                _menuSection(
                                  icon: Icons.settings_rounded,
                                  title: 'System',
                                  color: const Color(0xFF334155),
                                  children: [
                                    _menuItem(
                                      icon: Icons.settings_rounded,
                                      title: 'Settings',
                                      subtitle: 'app preferences',
                                      color: const Color(0xFF334155),
                                      onTap: () => _openFromMenu(
                                        StudentSettingsPage(
                                          username: widget.username,
                                          roleDescription:
                                              widget.roleDescription,
                                        ),
                                      ),
                                    ),
                                    _menuItem(
                                      icon: Icons.refresh_rounded,
                                      title: 'Refresh Snapshot',
                                      subtitle: 'reload dashboard',
                                      color: const Color(0xFF0EA5E9),
                                      onTap: _refreshSnapshot,
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 8),

                                InkWell(
                                  onTap: _logout,
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0x14EF4444),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: const Color(0x2EEF4444),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.logout_rounded,
                                          color: Color(0xFFEF4444),
                                        ),
                                        const SizedBox(width: 10),
                                        const Text(
                                          'Logout',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                            color: Color(0xFFEF4444),
                                          ),
                                        ),
                                        const Spacer(),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          color: Colors.grey.shade600,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 18),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ===================== REUSABLE WIDGETS =====================
class _QuickActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.grey.shade300),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _ActivityRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: Colors.grey.shade800),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ===================== PIE CHART =====================
class _PieSlice {
  final String label;
  final double value;
  final Color color;

  const _PieSlice({
    required this.label,
    required this.value,
    required this.color,
  });
}

class _PieChart extends StatelessWidget {
  final List<_PieSlice> slices;
  final double holeRadiusFactor;
  final String centerTextTop;
  final String centerTextBottom;

  const _PieChart({
    required this.slices,
    this.holeRadiusFactor = 0.6,
    this.centerTextTop = '',
    this.centerTextBottom = '',
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PiePainter(slices: slices, holeRadiusFactor: holeRadiusFactor),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              centerTextTop,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            Text(
              centerTextBottom,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PiePainter extends CustomPainter {
  final List<_PieSlice> slices;
  final double holeRadiusFactor;

  _PiePainter({required this.slices, required this.holeRadiusFactor});

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0, (s, p) => s + p.value);
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = math.min(size.width, size.height) / 2;

    final bgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * (1 - holeRadiusFactor)
      ..color = const Color(0xFFE5E7EB);

    canvas.drawCircle(
      center,
      radius * (holeRadiusFactor + (1 - holeRadiusFactor) / 2),
      bgPaint,
    );

    if (total <= 0) return;

    var start = -math.pi / 2;
    final stroke = radius * (1 - holeRadiusFactor);

    for (final s in slices) {
      final sweep = (s.value / total) * math.pi * 2;
      if (sweep <= 0) continue;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = s.color;

      final r = radius * (holeRadiusFactor + (1 - holeRadiusFactor) / 2);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        start,
        sweep,
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) {
    return oldDelegate.slices != slices ||
        oldDelegate.holeRadiusFactor != holeRadiusFactor;
  }
}

/// Placeholder screens so this file compiles immediately.
class _PlaceholderPage extends StatelessWidget {
  final String title;
  const _PlaceholderPage({required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        title: Text(title),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: Center(
        child: Text(
          '$title screen (connect your real page here)',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

// ===================== ✅ PRIME QR SCANNER PAGE (INTEGRATED) =====================
class PrimeQRScannerPage extends StatefulWidget {
  final String username;
  final String roleDescription;

  const PrimeQRScannerPage({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<PrimeQRScannerPage> createState() => _PrimeQRScannerPageState();
}

class _PrimeQRScannerPageState extends State<PrimeQRScannerPage> {
  MobileScannerController? controller;
  String? studentId;
  String? studentName;
  bool isProcessing = false;
  bool isSessionLoaded = false;

  @override
  void initState() {
    super.initState();
    initSession();
  }

  Future<void> initSession() async {
    final prefs = await SharedPreferences.getInstance();
    // Try to load previous ID, or default to the dashboard username if available
    studentId = prefs.getString('student_id') ?? widget.username;
    studentName = prefs.getString('student_name') ?? widget.username;
    
    controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
    
    setState(() => isSessionLoaded = true);
  }

  void showSnackBar(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(20),
    ));
  }

  Future<void> handleLogin() async {
    final idCtrl = TextEditingController(text: studentId);
    final nameCtrl = TextEditingController(text: studentName);
    
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(studentId == null ? "Student Login" : "Confirm ID"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: idCtrl, decoration: const InputDecoration(labelText: "Student ID (e.g. STU001)")),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "Full Name")),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('student_id', idCtrl.text.trim());
              await prefs.setString('student_name', nameCtrl.text.trim());
              setState(() {
                studentId = idCtrl.text.trim();
                studentName = nameCtrl.text.trim();
              });
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void onDetect(BarcodeCapture capture) {
    if (isProcessing) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null) return;

    isProcessing = true;
    controller?.stop();

    try {
      final data = jsonDecode(raw);
      processAttendance(data);
    } catch (e) {
      showSnackBar("Invalid QR Code Format", Colors.red);
      resumeScanner();
    }
  }

  Future<void> processAttendance(Map<String, dynamic> qrData) async {
    if (studentId == null) {
      showSnackBar("Please set your ID first", Colors.orange);
      resumeScanner();
      return;
    }

    final routineJson = qrData['routine'];
    final studentsJson = qrData['students'] as List?;
    
    if (routineJson == null || studentsJson == null) {
      showSnackBar("Invalid Class Data", Colors.red);
      resumeScanner();
      return;
    }

    // Validate if student belongs to this class
    final isValid = studentsJson.any((s) => s['id'].toString() == studentId);
    if (!isValid) {
      showSnackBar("You are not in this class list", Colors.red);
      resumeScanner();
      return;
    }

    final routine = RoutineModel.fromJson(routineJson);
    final now = DateTime.now();
    final date = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";

    final url = Uri.parse("https://powerrangers-spd.onrender.com/api/cms-student-attendance/add");

    final payload = {
      "stu_name": studentName ?? "Unknown",
      "stu_id": studentId,
      "teacher_id": routine.teacherId,
      "teacher_name": "",
      "student_sec": routine.section,
      "sem": routine.semester,
      "day": date,
      "attendance": "Present"
    };

    debugPrint("===== POSTING ATTENDANCE =====");
    debugPrint("Payload: ${jsonEncode(payload)}");

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 15));

      debugPrint("Response Code: ${response.statusCode}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        showSnackBar("Attendance Marked Successfully!", Colors.green);
      } else if (response.statusCode == 409) {
        showSnackBar("Already marked present today", Colors.orange);
      } else {
        showSnackBar("Server Error (${response.statusCode})", Colors.red);
      }
    } catch (e) {
      debugPrint("Network Error: $e");
      showSnackBar("Network Error. Check internet.", Colors.red);
    } finally {
      resumeScanner();
    }
  }

  void resumeScanner() {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        isProcessing = false;
        controller?.start();
      }
    });
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFFF7F7FB);
    const primary = Color(0xFF2563EB);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        centerTitle: false,
        titleSpacing: 8,
        title: const Text(
          'Prime QR Scanner',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
        ),
        actions: [
          IconButton(
            tooltip: 'Flash',
            onPressed: () => controller?.toggleTorch(),
            icon: const Icon(Icons.flash_off_rounded),
          ),
          IconButton(
            tooltip: 'My ID',
            onPressed: handleLogin,
            icon: const Icon(Icons.person_pin_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: isSessionLoaded ? Stack(
        children: [
          MobileScanner(controller: controller!, onDetect: onDetect),
          
          // Custom Overlay
          CustomPaint(
            painter: _ScannerOverlayPainter(
              borderColor: primary,
              borderRadius: 14,
              borderLength: 28,
              borderWidth: 7,
              cutOutSize: 250,
            ),
          ),

          // Bottom Card UI
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, offset: const Offset(0, 10))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(color: primary.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                        child: Icon(Icons.person, color: primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(studentName ?? "Unknown", style: const TextStyle(fontWeight: FontWeight.w900)),
                            Text("ID: ${studentId ?? 'Not Set'}", style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                          ],
                        ),
                      ),
                      TextButton(onPressed: handleLogin, child: const Text("Edit"))
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(),
                  const SizedBox(height: 10),
                  const Text("Point the camera at the Class QR Code", textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  if (isProcessing) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(minHeight: 4, borderRadius: BorderRadius.all(Radius.circular(2))),
                  ]
                ],
              ),
            ),
          )
        ],
      ) : const Center(child: CircularProgressIndicator()),
    );
  }
}

// Routine Model for parsing QR Data
class RoutineModel {
  final String teacherId;
  final String section;
  final String semester;

  RoutineModel({required this.teacherId, required this.section, required this.semester});

  factory RoutineModel.fromJson(Map<String, dynamic> json) {
    return RoutineModel(
      teacherId: json['drclassteacherid']?.toString() ?? '',
      section: json['stu_section']?.toString() ?? '',
      semester: json['stu_curr_semester']?.toString() ?? '',
    );
  }
}

// Custom Overlay Painter
class _ScannerOverlayPainter extends CustomPainter {
  final Color borderColor;
  final double borderRadius;
  final double borderLength;
  final double borderWidth;
  final double cutOutSize;

  _ScannerOverlayPainter({
    required this.borderColor,
    required this.borderRadius,
    required this.borderLength,
    required this.borderWidth,
    required this.cutOutSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double width = size.width;
    final double height = size.height;

    final Paint backgroundPaint = Paint()
      ..color = Colors.black.withOpacity(0.5)
      ..style = PaintingStyle.fill;

    final Path backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, width, height));

    final Path cutOutPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(width / 2, height / 2.2), // Slightly up
            width: cutOutSize,
            height: cutOutSize,
          ),
          Radius.circular(borderRadius),
        ),
      );

    final Path combinedPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      cutOutPath,
    );

    canvas.drawPath(combinedPath, backgroundPaint);

    final Paint borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth
      ..strokeCap = StrokeCap.round;

    final double half = cutOutSize / 2;
    final double left = (width / 2) - half;
    final double right = (width / 2) + half;
    final double top = (height / 2.2) - half;
    final double bottom = (height / 2.2) + half;

    // Corners
    canvas.drawPath(
      Path()
        ..moveTo(left, top + borderLength)
        ..lineTo(left, top + borderRadius)
        ..quadraticBezierTo(left, top, left + borderRadius, top)
        ..lineTo(left + borderLength, top),
      borderPaint,
    );

    canvas.drawPath(
      Path()
        ..moveTo(right - borderLength, top)
        ..lineTo(right - borderRadius, top)
        ..quadraticBezierTo(right, top, right, top + borderRadius)
        ..lineTo(right, top + borderLength),
      borderPaint,
    );

    canvas.drawPath(
      Path()
        ..moveTo(right, bottom - borderLength)
        ..lineTo(right, bottom - borderRadius)
        ..quadraticBezierTo(right, bottom, right - borderRadius, bottom)
        ..lineTo(right - borderLength, bottom),
      borderPaint,
    );

    canvas.drawPath(
      Path()
        ..moveTo(left + borderLength, bottom)
        ..lineTo(left + borderRadius, bottom)
        ..quadraticBezierTo(left, bottom, left, bottom - borderRadius)
        ..lineTo(left, bottom - borderLength),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}