// ✅ File: lib/TeacherDashboardPages/teacher_announcements_page.dart
// ✅ UI same as Teacher Notices/Events pages (Teacher dashboard style)
// ✅ Announcements List UI (placeholders) + Search + Pull-to-refresh (plug API later)

import 'package:flutter/material.dart';

class TeacherAnnouncementsPage extends StatefulWidget {
  final String teacherId;
  const TeacherAnnouncementsPage({super.key, required this.teacherId});

  @override
  State<TeacherAnnouncementsPage> createState() =>
      _TeacherAnnouncementsPageState();
}

class _TeacherAnnouncementsPageState extends State<TeacherAnnouncementsPage>
    with TickerProviderStateMixin {
  // Animations (same style)
  late final AnimationController _controller;
  late final Animation<double> _fadeHeader;
  late final Animation<double> _fadeBody;
  late final Animation<Offset> _slideHeader;
  late final Animation<Offset> _slideBody;

  bool _loading = false;
  String? _error;

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  // Demo / placeholder announcements (replace with API)
  final List<Map<String, String>> _allAnnouncements = [
    {
      'title': 'Semester Exam Schedule Update',
      'subtitle': 'Exam routine updated for 3rd & 5th semester. Please check.',
      'date': 'Today',
      'priority': 'High',
      'audience': 'All Teachers',
      'status': 'Active',
    },
    {
      'title': 'Faculty Meeting',
      'subtitle': 'Monthly review meeting in Seminar Hall at 2:30 PM.',
      'date': 'This Week',
      'priority': 'Medium',
      'audience': 'Faculty',
      'status': 'Active',
    },
    {
      'title': 'Holiday Notice',
      'subtitle': 'Campus will remain closed on account of local festival.',
      'date': 'Next Week',
      'priority': 'Low',
      'audience': 'All',
      'status': 'Active',
    },
    {
      'title': 'Submission Reminder',
      'subtitle': 'Please submit internal marks before Friday 6:00 PM.',
      'date': 'Last Week',
      'priority': 'High',
      'audience': 'Teachers',
      'status': 'Expired',
    },
  ];

  List<Map<String, String>> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _allAnnouncements;
    return _allAnnouncements.where((a) {
      final t = (a['title'] ?? '').toLowerCase();
      final s = (a['subtitle'] ?? '').toLowerCase();
      final p = (a['priority'] ?? '').toLowerCase();
      final au = (a['audience'] ?? '').toLowerCase();
      final st = (a['status'] ?? '').toLowerCase();
      return t.contains(q) ||
          s.contains(q) ||
          p.contains(q) ||
          au.contains(q) ||
          st.contains(q);
    }).toList();
  }

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fadeHeader = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
    );

    _fadeBody = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOut),
    );

    _slideHeader = Tween<Offset>(
      begin: const Offset(0, -0.04),
      end: Offset.zero,
    ).animate(_fadeHeader);

    _slideBody = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(_fadeBody);

    _controller.forward();

    _searchCtrl.addListener(() {
      setState(() => _query = _searchCtrl.text);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    // ✅ Placeholder refresh
    await Future.delayed(const Duration(milliseconds: 650));

    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = null;
    });
  }

  // ---------- UI helpers (same style) ----------
  Widget _pill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search announcements (title / priority / audience)',
                hintStyle:
                    TextStyle(color: Colors.grey.shade500, fontSize: 12.5),
                border: InputBorder.none,
              ),
            ),
          ),
          if (_query.trim().isNotEmpty)
            IconButton(
              tooltip: 'Clear',
              onPressed: () => _searchCtrl.clear(),
              icon: Icon(Icons.close_rounded, color: Colors.grey.shade600),
            ),
        ],
      ),
    );
  }

  Color _priorityColor(String p) {
    final x = p.toLowerCase();
    if (x.contains('high')) return const Color(0xFFEF4444);
    if (x.contains('medium')) return const Color(0xFFF97316);
    return const Color(0xFF22C55E);
  }

  IconData _priorityIcon(String p) {
    final x = p.toLowerCase();
    if (x.contains('high')) return Icons.priority_high_rounded;
    if (x.contains('medium')) return Icons.report_problem_rounded;
    return Icons.check_circle_rounded;
  }

  Color _statusColor(String s) {
    final x = s.toLowerCase();
    if (x.contains('active')) return const Color(0xFF2563EB);
    if (x.contains('expired')) return const Color(0xFF94A3B8);
    return const Color(0xFF22C55E);
  }

  Widget _announcementCard(Map<String, String> a) {
    final title = a['title'] ?? '';
    final subtitle = a['subtitle'] ?? '';
    final date = a['date'] ?? '-';
    final priority = a['priority'] ?? 'Low';
    final audience = a['audience'] ?? 'All';
    final status = a['status'] ?? 'Active';

    final prColor = _priorityColor(priority);
    final stColor = _statusColor(status);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        // ✅ Detail bottom sheet (same style)
        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          builder: (_) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(22),
                  topRight: Radius.circular(22),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: prColor.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: prColor.withOpacity(0.18)),
                        ),
                        alignment: Alignment.center,
                        child: Icon(_priorityIcon(priority), color: prColor),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill(
                        icon: Icons.flag_rounded,
                        label: priority,
                        color: prColor,
                      ),
                      _pill(
                        icon: Icons.group_rounded,
                        label: audience,
                        color: const Color(0xFF7C3AED),
                      ),
                      _pill(
                        icon: Icons.access_time_rounded,
                        label: date,
                        color: const Color(0xFF2563EB),
                      ),
                      _pill(
                        icon: Icons.toggle_on_rounded,
                        label: status,
                        color: stColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('OK'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 12,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: prColor.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: prColor.withOpacity(0.18)),
              ),
              alignment: Alignment.center,
              child: Icon(_priorityIcon(priority), color: prColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill(
                        icon: Icons.access_time_rounded,
                        label: date,
                        color: const Color(0xFF2563EB),
                      ),
                      _pill(
                        icon: Icons.group_rounded,
                        label: audience,
                        color: const Color(0xFF7C3AED),
                      ),
                      _pill(
                        icon: Icons.toggle_on_rounded,
                        label: status,
                        color: stColor,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade500),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB).withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF2563EB).withOpacity(0.18),
              ),
            ),
            alignment: Alignment.center,
            child:
                const Icon(Icons.campaign_rounded, color: Color(0xFF2563EB)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'No announcements found for "$_query".',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Build ----------
  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2563EB);
    final list = _filtered;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      body: SafeArea(
        child: Column(
          children: [
            // ✅ Header (same feel)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: SlideTransition(
                position: _slideHeader,
                child: FadeTransition(
                  opacity: _fadeHeader,
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => Navigator.of(context).pop(),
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
                          child: Icon(Icons.arrow_back_rounded,
                              size: 22, color: Colors.grey.shade800),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF2563EB),
                              Color(0xFF22C55E),
                            ],
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'A',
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
                              'Teacher',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Text(
                              'Announcements',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _loading ? null : _refresh,
                        icon: const Icon(Icons.refresh_rounded),
                        tooltip: 'Refresh',
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ✅ Info Tag
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FadeTransition(
                  opacity: _fadeHeader,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified_user_rounded,
                            size: 16, color: primaryColor),
                        const SizedBox(width: 6),
                        Text(
                          'Teacher Announcements • ${widget.teacherId}',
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

            // ✅ Body
            Expanded(
              child: SlideTransition(
                position: _slideBody,
                child: FadeTransition(
                  opacity: _fadeBody,
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Search
                          _searchBar(),
                          const SizedBox(height: 12),

                          if (_error != null) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.red.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: Colors.red.withOpacity(0.25)),
                              ),
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: Colors.redAccent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          Row(
                            children: [
                              const Text(
                                'All Announcements',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Spacer(),
                              if (_loading)
                                Row(
                                  children: const [
                                    SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                    SizedBox(width: 8),
                                    Text('Loading...',
                                        style: TextStyle(fontSize: 12)),
                                  ],
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(999),
                                    border:
                                        Border.all(color: Colors.grey.shade200),
                                  ),
                                  child: Text(
                                    '${list.length} items',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade700,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          if (!_loading && list.isEmpty) _emptyState(),

                          if (_loading) ...[
                            // lightweight skeleton list
                            ...List.generate(4, (i) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border:
                                        Border.all(color: Colors.grey.shade200),
                                  ),
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 46,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade200,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade200,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            Container(
                                              height: 10,
                                              width: 220,
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade200,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ] else ...[
                            ...list.map((a) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _announcementCard(a),
                                )),
                          ],

                          const SizedBox(height: 18),
                          Text(
                            'Tip: Tap an announcement to view details.',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
