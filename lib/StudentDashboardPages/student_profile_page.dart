// ✅ File: lib/StudentDashboardPages/student_profile_page.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/api_endpoints.dart';

import '../login_page.dart';

class Api {
  static String get baseUrl => ApiEndpoints.baseUrl;
  static String get apiPrefix => ApiEndpoints.apiPrefix;

  static String join(String base, String path) {
    final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final p = path.startsWith('/') ? path : '/$path';
    return '$b$p';
  }
}

class StudentProfilePage extends StatefulWidget {
  final String username;
  final String roleDescription;

  const StudentProfilePage({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends State<StudentProfilePage> {
  bool _loading = true;
  String? _error;

  Map<String, dynamic> _profile = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(_fetchProfile);
  }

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

    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    if (token != null && token.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${token.trim()}';
    }
    return headers;
  }

  String _q(String v) => Uri.encodeComponent(v);

  Future<Map<String, dynamic>> _requestProfile() async {
    final u = widget.username.trim();
    final prefix = Api.apiPrefix;

    // ✅ Try most common endpoints (so you don't get stuck on 404)
    final candidates = <String>[
      '$prefix/student-dtls?userid=${_q(u)}',
      '$prefix/student-dtls/$u',
      '$prefix/students/$u',
      '$prefix/student/profile?userid=${_q(u)}',
      '$prefix/student/profile/$u',
      '$prefix/student/me',
      '$prefix/students/me',
    ];

    http.Response? lastRes;
    final headers = await _authHeaders();

    for (final path in candidates) {
      final url = Api.join(Api.baseUrl, path);

      try {
        final res = await http
            .get(Uri.parse(url), headers: headers)
            .timeout(const Duration(seconds: 20));
        lastRes = res;

        if (res.statusCode >= 200 && res.statusCode < 300) {
          final decoded = jsonDecode(res.body);

          if (decoded is Map) {
            // Most APIs: { data: {...} } or directly {...}
            final data = decoded['data'];
            if (data is Map) return Map<String, dynamic>.from(data);
            return Map<String, dynamic>.from(decoded);
          }

          // If API returns list, pick first
          if (decoded is List && decoded.isNotEmpty) {
            final first = decoded.first;
            if (first is Map) return Map<String, dynamic>.from(first);
          }

          return {};
        }

        if (res.statusCode == 404) continue; // try next candidate
        break; // stop on 500/401/etc
      } catch (_) {
        // try next
        continue;
      }
    }

    final status = lastRes?.statusCode ?? 0;
    final body = (lastRes?.body ?? '').trim();
    final snippet = body.isEmpty
        ? ''
        : ' | ${body.length > 160 ? body.substring(0, 160) : body}';
    throw 'Failed to load student profile (HTTP $status)$snippet';
  }

  Future<void> _fetchProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await _requestProfile();
      if (!mounted) return;
      setState(() {
        _profile = data;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth');
    await prefs.remove('sessionUser');

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  // ----------------- Safe pick helpers -----------------
  String _pickStr(List<String> keys, {String fallback = '—'}) {
    for (final k in keys) {
      final v = _profile[k];
      if (v != null && v.toString().trim().isNotEmpty)
        return v.toString().trim();
    }
    return fallback;
  }

  String _studentName() {
    final n = _pickStr([
      'stuname',
      'student_name',
      'name',
      'username',
    ], fallback: widget.username);
    return n;
  }

  String _studentId() =>
      _pickStr(['stuid', 'student_id', 'stu_id', 'id'], fallback: '—');

  String _course() => _pickStr([
    'course_name',
    'course',
    'stu_course',
    'stu_course_id',
  ], fallback: '—');

  String _semester() => _pickStr([
    'semester',
    'sem',
    'stu_curr_semester',
    'current_semester',
  ], fallback: '—');

  String _email() =>
      _pickStr(['stuemailid', 'email', 'student_email'], fallback: '—');

  String _phone() =>
      _pickStr(['stumob1', 'phone', 'mobile', 'student_phone'], fallback: '—');

  String _altPhone() =>
      _pickStr(['stumob2', 'alt_phone', 'alternate_phone'], fallback: '—');

  String _roll() =>
      _pickStr(['stu_rollnumber', 'roll', 'roll_no'], fallback: '—');

  String _regn() =>
      _pickStr(['stu_regn_number', 'regn', 'registration_no'], fallback: '—');

  String _gender() => _pickStr(['stugender', 'gender'], fallback: '—');

  String _dob() => _pickStr(['studob', 'dob', 'date_of_birth'], fallback: '—');

  String _admissionDate() =>
      _pickStr(['stuadmissiondt', 'admission_date'], fallback: '—');

  String _category() => _pickStr(['stucategory', 'category'], fallback: '—');

  String _caste() => _pickStr(['stucaste', 'caste'], fallback: '—');

  // ----------------- UI builders (same style) -----------------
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

  Widget _skeletonLine({double h = 10}) {
    return Container(
      height: h,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? color,
  }) {
    final c = color ?? Colors.grey.shade700;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: c.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.withOpacity(0.15)),
            ),
            child: Icon(icon, size: 18, color: c),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        t,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w900,
          color: Colors.grey.shade900,
        ),
      ),
    );
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.trim().isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'S';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF2563EB);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _fetchProfile,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchProfile,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Top profile card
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
                    child: Text(
                      _initials(_studentName()),
                      style: const TextStyle(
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
                          _loading ? 'Loading...' : _studentName(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: primary.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: primary.withOpacity(0.18),
                            ),
                          ),
                          child: Text(
                            widget.roleDescription,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: primary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            if (_error != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.red.withOpacity(0.25)),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Quick chips card
            _card(
              child: _loading
                  ? Column(
                      children: [
                        _skeletonLine(),
                        const SizedBox(height: 10),
                        _skeletonLine(),
                      ],
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _chip(
                          'Student ID: ${_studentId()}',
                          const Color(0xFF2563EB),
                        ),
                        _chip('Course: ${_course()}', const Color(0xFFF97316)),
                        _chip(
                          'Semester: ${_semester()}',
                          const Color(0xFF7C3AED),
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 16),

            _sectionTitle('Academic Info'),
            _card(
              child: _loading
                  ? Column(
                      children: [
                        _skeletonLine(),
                        const SizedBox(height: 12),
                        _skeletonLine(),
                        const SizedBox(height: 12),
                        _skeletonLine(),
                      ],
                    )
                  : Column(
                      children: [
                        _infoRow(
                          icon: Icons.badge_rounded,
                          label: 'Student ID',
                          value: _studentId(),
                          color: const Color(0xFF2563EB),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.menu_book_rounded,
                          label: 'Course',
                          value: _course(),
                          color: const Color(0xFFF97316),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.timeline_rounded,
                          label: 'Semester',
                          value: _semester(),
                          color: const Color(0xFF7C3AED),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.confirmation_number_rounded,
                          label: 'Roll No',
                          value: _roll(),
                          color: const Color(0xFF0EA5E9),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.app_registration_rounded,
                          label: 'Registration No',
                          value: _regn(),
                          color: const Color(0xFF22C55E),
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 16),

            _sectionTitle('Contact Info'),
            _card(
              child: _loading
                  ? Column(
                      children: [
                        _skeletonLine(),
                        const SizedBox(height: 12),
                        _skeletonLine(),
                        const SizedBox(height: 12),
                        _skeletonLine(),
                      ],
                    )
                  : Column(
                      children: [
                        _infoRow(
                          icon: Icons.email_rounded,
                          label: 'Email',
                          value: _email(),
                          color: const Color(0xFF2563EB),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.phone_rounded,
                          label: 'Phone',
                          value: _phone(),
                          color: const Color(0xFF22C55E),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.phone_in_talk_rounded,
                          label: 'Alternate Phone',
                          value: _altPhone(),
                          color: const Color(0xFFF97316),
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 16),

            _sectionTitle('Personal Info'),
            _card(
              child: _loading
                  ? Column(
                      children: [
                        _skeletonLine(),
                        const SizedBox(height: 12),
                        _skeletonLine(),
                        const SizedBox(height: 12),
                        _skeletonLine(),
                      ],
                    )
                  : Column(
                      children: [
                        _infoRow(
                          icon: Icons.wc_rounded,
                          label: 'Gender',
                          value: _gender(),
                          color: const Color(0xFF7C3AED),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.cake_rounded,
                          label: 'Date of Birth',
                          value: _dob(),
                          color: const Color(0xFF0EA5E9),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.date_range_rounded,
                          label: 'Admission Date',
                          value: _admissionDate(),
                          color: const Color(0xFF22C55E),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.category_rounded,
                          label: 'Category',
                          value: _category(),
                          color: const Color(0xFFF97316),
                        ),
                        const Divider(height: 1),
                        _infoRow(
                          icon: Icons.groups_rounded,
                          label: 'Caste',
                          value: _caste(),
                          color: const Color(0xFF2563EB),
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 16),

            // Logout card (same style)
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _logout,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x14EF4444),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0x2EEF4444)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.logout_rounded, color: Color(0xFFEF4444)),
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

            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }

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
}
