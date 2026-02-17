// ✅ File: lib/StudentDashboardPages/student_subjects_page.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/api_endpoints.dart';

class StudentSubjectsPage extends StatefulWidget {
  final String username;
  final String roleDescription;

  const StudentSubjectsPage({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<StudentSubjectsPage> createState() => _StudentSubjectsPageState();
}

class _StudentSubjectsPageState extends State<StudentSubjectsPage>
    with TickerProviderStateMixin {
  static const Color _primary = Color(0xFF2563EB);

  // ---- animations (same feel) ----
  late final AnimationController _pageCtrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  // ---- shimmer ----
  late final AnimationController _shimmerCtrl;
  late final Animation<double> _shimmer;

  // ---- data ----
  bool _loading = true;
  String? _error;

  final TextEditingController _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _filtered = [];

  // You can set your real endpoint here.
  // If you already have an API for student subjects, replace this path.
  // Example: /api/student/subjects OR /api/subjects/student
  String get _endpoint {
    // Use centralized config
    return '${ApiEndpoints.apiPrefix}/student/subjects';
  }

  @override
  void initState() {
    super.initState();

    _pageCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    _fade = CurvedAnimation(parent: _pageCtrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _pageCtrl, curve: Curves.easeOutCubic));

    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _shimmer = CurvedAnimation(parent: _shimmerCtrl, curve: Curves.easeInOut);
    _shimmerCtrl.repeat(reverse: true);

    _searchCtrl.addListener(_applySearch);

    Future.microtask(() async {
      _pageCtrl.forward();
      await _fetchSubjects();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _pageCtrl.dispose();
    _shimmerCtrl.dispose();
    super.dispose();
  }

  // ------------------ Auth headers (same pattern) ------------------
  Future<Map<String, String>> _authHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    String? token;

    final authStr = prefs.getString('auth');
    if (authStr != null) {
      try {
        final decoded = jsonDecode(authStr);
        if (decoded is Map) {
          final m = Map<String, dynamic>.from(decoded);
          token = (m['token'] ?? m['jwt'] ?? m['access_token'])?.toString();
        }
      } catch (_) {}
    }

    final headers = <String, String>{'Accept': 'application/json'};
    if (token != null && token.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${token.trim()}';
    }
    return headers;
  }

  // ------------------ Fetch subjects ------------------
  Future<void> _fetchSubjects() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final headers = await _authHeaders();
      final uri = Uri.parse('${ApiEndpoints.baseUrl}$_endpoint');
      final res = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 18));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);

        // Accept many shapes:
        // {data:[...]}, {rows:[...]}, [...] etc.
        List list = [];
        if (decoded is List) {
          list = decoded;
        } else if (decoded is Map) {
          final m = Map<String, dynamic>.from(decoded);
          if (m['data'] is List) list = m['data'];
          if (m['rows'] is List) list = m['rows'];
          if (m['items'] is List) list = m['items'];
          if (list.isEmpty && m['result'] is List) list = m['result'];
        }

        _subjects = list
            .whereType<dynamic>()
            .map(
              (e) =>
                  e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{},
            )
            .where((e) => e.isNotEmpty)
            .toList();

        // If empty but API OK, still show empty state.
        _applySearch();
      } else {
        // fallback demo data so UI works always
        _subjects = _demoSubjects();
        _applySearch();
        _error = 'API failed (HTTP ${res.statusCode}). Showing demo subjects.';
      }
    } on TimeoutException {
      _subjects = _demoSubjects();
      _applySearch();
      _error = 'Timeout. Showing demo subjects.';
    } catch (e) {
      _subjects = _demoSubjects();
      _applySearch();
      _error = 'Failed to load from API. Showing demo subjects.';
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> _demoSubjects() {
    return [
      {
        "subject_code": "CSE-301",
        "subject_name": "Database Management Systems",
        "teacher": "Prof. A. Roy",
        "semester": "Sem 5",
        "credits": 4,
        "type": "Core",
        "status": "Ongoing",
        "progress": 0.62,
      },
      {
        "subject_code": "CSE-303",
        "subject_name": "Operating Systems",
        "teacher": "Prof. M. Das",
        "semester": "Sem 5",
        "credits": 4,
        "type": "Core",
        "status": "Ongoing",
        "progress": 0.48,
      },
      {
        "subject_code": "CSE-305",
        "subject_name": "Computer Networks",
        "teacher": "Prof. S. Dutta",
        "semester": "Sem 5",
        "credits": 3,
        "type": "Core",
        "status": "Ongoing",
        "progress": 0.35,
      },
      {
        "subject_code": "CSE-307",
        "subject_name": "AI Foundations",
        "teacher": "Prof. N. Sen",
        "semester": "Sem 5",
        "credits": 3,
        "type": "Elective",
        "status": "Ongoing",
        "progress": 0.72,
      },
      {
        "subject_code": "HSM-201",
        "subject_name": "Professional Communication",
        "teacher": "Ms. R. Paul",
        "semester": "Sem 5",
        "credits": 2,
        "type": "AECC",
        "status": "Ongoing",
        "progress": 0.55,
      },
    ];
  }

  // ------------------ search filter ------------------
  void _applySearch() {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) {
      _filtered = List<Map<String, dynamic>>.from(_subjects);
    } else {
      _filtered = _subjects.where((s) {
        final name = (s['subject_name'] ?? s['name'] ?? s['title'] ?? '')
            .toString()
            .toLowerCase();
        final code = (s['subject_code'] ?? s['code'] ?? s['subjectid'] ?? '')
            .toString()
            .toLowerCase();
        final teacher =
            (s['teacher'] ?? s['teacher_name'] ?? s['faculty'] ?? '')
                .toString()
                .toLowerCase();
        return name.contains(q) || code.contains(q) || teacher.contains(q);
      }).toList();
    }
    if (mounted) setState(() {});
  }

  // ------------------ UI helpers (same style) ------------------
  Widget _chip(String text, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withOpacity(0.18)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _card({required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: child,
    );
  }

  Widget _skeletonBox({double? w, double? h, BorderRadius? br}) {
    return FadeTransition(
      opacity: _shimmer,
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

  Widget _subjectSkeleton() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _skeletonBox(w: 42, h: 42, br: BorderRadius.circular(14)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _skeletonBox(w: 160, h: 12),
                    const SizedBox(height: 8),
                    _skeletonBox(w: 120, h: 10),
                  ],
                ),
              ),
              _skeletonBox(w: 46, h: 10, br: BorderRadius.circular(999)),
            ],
          ),
          const SizedBox(height: 12),
          _skeletonBox(w: double.infinity, h: 10),
          const SizedBox(height: 8),
          _skeletonBox(w: 220, h: 10),
          const SizedBox(height: 12),
          _skeletonBox(
            w: double.infinity,
            h: 8,
            br: BorderRadius.circular(999),
          ),
        ],
      ),
    );
  }

  Color _typeColor(String type) {
    final t = type.toLowerCase();
    if (t.contains('core')) return const Color(0xFF2563EB);
    if (t.contains('elect')) return const Color(0xFF7C3AED);
    if (t.contains('aecc') || t.contains('human'))
      return const Color(0xFFF97316);
    return const Color(0xFF0EA5E9);
  }

  // ------------------ open details bottom sheet ------------------
  void _openSubjectDetails(Map<String, dynamic> s) {
    final name = (s['subject_name'] ?? s['name'] ?? 'Subject').toString();
    final code = (s['subject_code'] ?? s['code'] ?? '—').toString();
    final teacher = (s['teacher'] ?? s['teacher_name'] ?? s['faculty'] ?? '—')
        .toString();
    final sem = (s['semester'] ?? s['sem'] ?? '—').toString();
    final credits = (s['credits'] ?? s['credit'] ?? '—').toString();
    final type = (s['type'] ?? s['category'] ?? '—').toString();
    final status = (s['status'] ?? '—').toString();
    final p = (s['progress'] is num) ? (s['progress'] as num).toDouble() : null;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFFF7F7FB),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: _primary.withOpacity(0.08),
                        border: Border.all(color: _primary.withOpacity(0.18)),
                      ),
                      child: const Icon(
                        Icons.menu_book_rounded,
                        color: _primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            code,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _chip(status, const Color(0xFF22C55E)),
                  ],
                ),
                const SizedBox(height: 12),

                _card(
                  child: Column(
                    children: [
                      _kv('Teacher', teacher),
                      const Divider(height: 16),
                      _kv('Semester', sem),
                      const Divider(height: 16),
                      _kv('Credits', credits),
                      const Divider(height: 16),
                      _kv('Type', type),
                      if (p != null) ...[
                        const Divider(height: 16),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Progress',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: p.clamp(0, 1),
                            minHeight: 9,
                            backgroundColor: Colors.grey.shade200,
                            valueColor: AlwaysStoppedAnimation<Color>(_primary),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${(p * 100).toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.check_circle_rounded),
                    label: const Text('Close'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _kv(String k, String v) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            k,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            v,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade900,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    );
  }

  // ------------------ page build ------------------
  @override
  Widget build(BuildContext context) {
    final total = _subjects.length;
    final shown = _filtered.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        title: const Text('Subjects'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _fetchSubjects,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header bar (same style)
              _card(
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2563EB), Color(0xFF22C55E)],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'S',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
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
                          const SizedBox(height: 3),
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
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _chip('Total: $total', _primary),
                              _chip('Showing: $shown', const Color(0xFF7C3AED)),
                              if (_error != null)
                                _chip('Demo Mode', const Color(0xFFF97316)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Search bar (same feel as teacher pages)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, color: Colors.grey.shade500),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Search by subject / code / teacher',
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (_searchCtrl.text.trim().isNotEmpty)
                      InkWell(
                        onTap: () {
                          _searchCtrl.clear();
                          _applySearch();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 10),
                _card(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: Color(0xFFF97316),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade800,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // List
              if (_loading) ...[
                _subjectSkeleton(),
                const SizedBox(height: 10),
                _subjectSkeleton(),
                const SizedBox(height: 10),
                _subjectSkeleton(),
              ] else if (_filtered.isEmpty) ...[
                _card(
                  child: Column(
                    children: [
                      const Icon(
                        Icons.inbox_rounded,
                        size: 34,
                        color: _primary,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'No subjects found',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Try clearing the search or check your subject allocation.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ] else ...[
                ..._filtered.map((s) {
                  final name = (s['subject_name'] ?? s['name'] ?? 'Subject')
                      .toString();
                  final code =
                      (s['subject_code'] ?? s['code'] ?? s['subjectid'] ?? '—')
                          .toString();
                  final teacher =
                      (s['teacher'] ?? s['teacher_name'] ?? s['faculty'] ?? '—')
                          .toString();
                  final sem = (s['semester'] ?? s['sem'] ?? '—').toString();
                  final credits = (s['credits'] ?? s['credit'] ?? '—')
                      .toString();
                  final type = (s['type'] ?? s['category'] ?? '—').toString();
                  final status = (s['status'] ?? 'Ongoing').toString();
                  final progress = (s['progress'] is num)
                      ? (s['progress'] as num).toDouble()
                      : null;

                  final tc = _typeColor(type);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _openSubjectDetails(s),
                      child: _card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    color: tc.withOpacity(0.10),
                                    border: Border.all(
                                      color: tc.withOpacity(0.18),
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.menu_book_rounded,
                                    color: tc,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '$code • $teacher',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade600,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                _chip(status, const Color(0xFF22C55E)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _chip(sem, const Color(0xFF7C3AED)),
                                _chip(
                                  'Credits: $credits',
                                  const Color(0xFF0EA5E9),
                                ),
                                _chip(type, tc),
                              ],
                            ),
                            if (progress != null) ...[
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: progress.clamp(0, 1),
                                  minHeight: 9,
                                  backgroundColor: Colors.grey.shade200,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        _primary,
                                      ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '${(progress * 100).toStringAsFixed(0)}% covered',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade700,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
