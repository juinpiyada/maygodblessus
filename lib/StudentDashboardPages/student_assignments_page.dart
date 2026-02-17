// ✅ File: lib/StudentDashboardPages/student_assignments_page.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../core/config/api_endpoints.dart';

class StudentAssignmentsPage extends StatefulWidget {
  final String username;
  final String roleDescription;

  const StudentAssignmentsPage({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<StudentAssignmentsPage> createState() => _StudentAssignmentsPageState();
}

class Api {
  static String get baseUrl => ApiEndpoints.baseUrl;

  static String join(String base, String path) {
    final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final p = path.startsWith('/') ? path : '/$path';
    return '$b$p';
  }
}

/// ----------------- Model -----------------
class AssignmentItem {
  final String id;
  final String title;
  final String subject;
  final String description;
  final String dueDate;
  final String status; // pending/submitted/checked etc (best effort)

  AssignmentItem({
    required this.id,
    required this.title,
    required this.subject,
    required this.description,
    required this.dueDate,
    required this.status,
  });

  factory AssignmentItem.fromAny(dynamic raw) {
    final m = (raw is Map) ? raw : <String, dynamic>{};

    String pickStr(List<String> keys, {String def = ''}) {
      for (final k in keys) {
        final v = m[k];
        if (v != null && v.toString().trim().isNotEmpty) return v.toString();
      }
      return def;
    }

    final id = pickStr(['assignment_id', 'id', 'assgn_id', 'aid'], def: '');
    final title = pickStr([
      'title',
      'assignment_title',
      'name',
      'heading',
    ], def: 'Assignment');
    final subject = pickStr([
      'subject',
      'subname',
      'course',
      'paper',
    ], def: '—');
    final desc = pickStr([
      'description',
      'details',
      'message',
      'body',
      'content',
      'instructions',
    ], def: '');
    final due = pickStr([
      'due_date',
      'dueDate',
      'deadline',
      'last_date',
      'submission_date',
    ], def: '');
    final status = pickStr(['status', 'state'], def: 'pending');

    return AssignmentItem(
      id: id,
      title: title,
      subject: subject,
      description: desc,
      dueDate: due,
      status: status,
    );
  }
}

class _StudentAssignmentsPageState extends State<StudentAssignmentsPage> {
  final ScrollController _scroll = ScrollController();

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  int _page = 1;
  final int _limit = 8;
  bool _hasMore = true;

  final List<AssignmentItem> _items = [];

  @override
  void initState() {
    super.initState();
    _fetch(firstLoad: true);

    _scroll.addListener(() {
      if (!_hasMore || _loadingMore || _loading) return;
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 120) {
        _fetchMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _fetch({required bool firstLoad}) async {
    if (firstLoad) {
      setState(() {
        _loading = true;
        _error = null;
        _items.clear();
        _page = 1;
        _hasMore = true;
      });
    } else {
      setState(() => _error = null);
    }

    try {
      final list = await _requestAssignments(page: _page, limit: _limit);

      if (!mounted) return;
      setState(() {
        _items.addAll(list);
        _hasMore = list.length >= _limit;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _fetchMore() async {
    if (!_hasMore) return;
    setState(() => _loadingMore = true);

    try {
      final nextPage = _page + 1;
      final list = await _requestAssignments(page: nextPage, limit: _limit);

      if (!mounted) return;
      setState(() {
        _page = nextPage;
        _items.addAll(list);
        _hasMore = list.length >= _limit;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  Future<void> _onRefresh() async {
    await _fetch(firstLoad: true);
  }

  /// Tries common endpoints (so you avoid 404 easily)
  Future<List<AssignmentItem>> _requestAssignments({
    required int page,
    required int limit,
  }) async {
    final candidates = <String>[
      '/api/assignments/view-assignments?page=$page&limit=$limit',
      '/api/assignments?page=$page&limit=$limit',
      '/api/student-assignments?page=$page&limit=$limit',
      '/api/assignment?page=$page&limit=$limit',
    ];

    http.Response? lastRes;

    for (final path in candidates) {
      final url = Api.join(Api.baseUrl, path);
      final res = await http.get(
        Uri.parse(url),
        headers: {'Accept': 'application/json'},
      );
      lastRes = res;

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return _parseAssignments(res.body);
      }

      if (res.statusCode == 404) continue;
      break; // stop on 500/401/etc
    }

    final status = lastRes?.statusCode ?? 0;
    final body = (lastRes?.body ?? '').trim();
    final hint = body.isEmpty
        ? ''
        : ' | ${body.length > 120 ? body.substring(0, 120) : body}';
    throw 'Failed to load assignments (HTTP $status)$hint';
  }

  List<AssignmentItem> _parseAssignments(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return [];

    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw 'Server returned non-JSON response';
    }

    dynamic list = (decoded is Map
        ? (decoded['data'] ??
              decoded['rows'] ??
              decoded['results'] ??
              decoded['assignments'])
        : decoded);

    if (list is Map) {
      list = list['items'] ?? list['rows'] ?? list['results'];
    }

    if (list is! List) return [];
    return list.map((e) => AssignmentItem.fromAny(e)).toList();
  }

  Color _statusColor(String status) {
    final s = status.toLowerCase().trim();
    if (s.contains('submit') || s.contains('done') || s.contains('complete'))
      return const Color(0xFF22C55E);
    if (s.contains('check') || s.contains('review'))
      return const Color(0xFF7C3AED);
    return const Color(0xFFF97316); // pending/default
  }

  String _statusText(String status) {
    final s = status.trim();
    if (s.isEmpty) return 'Pending';
    return s[0].toUpperCase() + s.substring(1);
  }

  void _openDetail(AssignmentItem a) {
    final badgeColor = _statusColor(a.status);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(22),
              topRight: Radius.circular(22),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9).withOpacity(0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF0EA5E9).withOpacity(0.20),
                      ),
                    ),
                    child: const Icon(
                      Icons.assignment_rounded,
                      color: Color(0xFF0EA5E9),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      a.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: badgeColor.withOpacity(0.22)),
                    ),
                    child: Text(
                      _statusText(a.status),
                      style: TextStyle(
                        fontSize: 11,
                        color: badgeColor,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      a.subject.trim().isEmpty ? '—' : a.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              if (a.dueDate.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Due: ${a.dueDate}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  (a.description.trim().isEmpty)
                      ? 'No details available.'
                      : a.description,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text(
                    'Close',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        title: const Text('Assignments'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : () => _fetch(firstLoad: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          children: [
            _topCard(),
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
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (_loading) ...[
              _cardSkeleton(),
              _cardSkeleton(),
              _cardSkeleton(),
            ] else if (_items.isEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5E9).withOpacity(0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.info_outline_rounded,
                        color: Color(0xFF0EA5E9),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'No assignments available right now.',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              ..._items.map((a) => _assignmentCard(a)),
              if (_loadingMore) ...[
                const SizedBox(height: 8),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _topCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFF0EA5E9).withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF0EA5E9).withOpacity(0.20),
              ),
            ),
            child: const Icon(
              Icons.assignment_rounded,
              color: Color(0xFF0EA5E9),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.username,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.roleDescription,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _assignmentCard(AssignmentItem a) {
    final badgeColor = _statusColor(a.status);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openDetail(a),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFF0EA5E9).withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.assignment_rounded,
                color: Color(0xFF0EA5E9),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          a.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: badgeColor.withOpacity(0.22),
                          ),
                        ),
                        child: Text(
                          _statusText(a.status),
                          style: TextStyle(
                            fontSize: 10,
                            color: badgeColor,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    a.subject.trim().isEmpty ? '—' : a.subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    a.dueDate.trim().isEmpty
                        ? 'Tap to view details'
                        : 'Due: ${a.dueDate}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade500),
          ],
        ),
      ),
    );
  }

  Widget _cardSkeleton() {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
        ],
      ),
    );
  }
}
