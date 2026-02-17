// ✅ File: lib/StudentDashboardPages/student_attendance_page.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../core/config/api_endpoints.dart';

class StudentAttendancePage extends StatefulWidget {
  final String username;
  final String roleDescription;

  const StudentAttendancePage({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<StudentAttendancePage> createState() => _StudentAttendancePageState();
}

class Api {
  static String get baseUrl => ApiEndpoints.baseUrl;

  static String join(String base, String path) {
    final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final p = path.startsWith('/') ? path : '/$path';
    return '$b$p';
  }
}

/// ----------------- Models -----------------
class AttendanceSummary {
  final int present;
  final int absent;
  final int total;

  const AttendanceSummary({
    required this.present,
    required this.absent,
    required this.total,
  });

  double get percent => total <= 0 ? 0 : (present / total) * 100;
}

class AttendanceRow {
  final String id;
  final String date; // yyyy-mm-dd or formatted string
  final String subject; // optional
  final String status; // present/absent/late etc
  final String remark; // optional

  AttendanceRow({
    required this.id,
    required this.date,
    required this.subject,
    required this.status,
    required this.remark,
  });

  factory AttendanceRow.fromAny(dynamic raw) {
    final m = (raw is Map) ? raw : <String, dynamic>{};

    String pickStr(List<String> keys, {String def = ''}) {
      for (final k in keys) {
        final v = m[k];
        if (v != null && v.toString().trim().isNotEmpty) return v.toString();
      }
      return def;
    }

    return AttendanceRow(
      id: pickStr(['attendance_id', 'id', 'att_id', 'aid'], def: ''),
      date: pickStr(['date', 'att_date', 'attendance_date', 'day'], def: ''),
      subject: pickStr(['subject', 'subname', 'paper', 'course'], def: '—'),
      status: pickStr(['status', 'state', 'attendance_status'], def: 'present'),
      remark: pickStr(['remark', 'note', 'comments', 'description'], def: ''),
    );
  }
}

class _StudentAttendancePageState extends State<StudentAttendancePage> {
  final ScrollController _scroll = ScrollController();

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  int _page = 1;
  final int _limit = 10;
  bool _hasMore = true;

  AttendanceSummary _summary = const AttendanceSummary(
    present: 0,
    absent: 0,
    total: 0,
  );
  final List<AttendanceRow> _rows = [];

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

  Future<void> _onRefresh() async {
    await _fetch(firstLoad: true);
  }

  Future<void> _fetch({required bool firstLoad}) async {
    if (firstLoad) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
        _hasMore = true;
        _rows.clear();
        _summary = const AttendanceSummary(present: 0, absent: 0, total: 0);
      });
    } else {
      setState(() => _error = null);
    }

    try {
      final result = await _requestAttendance(page: _page, limit: _limit);
      if (!mounted) return;

      setState(() {
        _summary = result.summary;
        _rows.addAll(result.rows);
        _hasMore = result.rows.length >= _limit;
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
      final result = await _requestAttendance(page: nextPage, limit: _limit);

      if (!mounted) return;
      setState(() {
        _page = nextPage;
        _rows.addAll(result.rows);
        _hasMore = result.rows.length >= _limit;
        // summary remains same (month summary), do not overwrite if API returns same
        _summary = result.summary.total > 0 ? result.summary : _summary;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  /// Tries common endpoints to avoid 404 issues
  Future<_AttendanceResult> _requestAttendance({
    required int page,
    required int limit,
  }) async {
    final candidates = <String>[
      '/api/attendance/view-attendance?page=$page&limit=$limit',
      '/api/attendance?page=$page&limit=$limit',
      '/api/student-attendance?page=$page&limit=$limit',
      '/api/attendances?page=$page&limit=$limit',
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
        return _parseAttendance(res.body);
      }

      if (res.statusCode == 404) continue;
      break; // stop on 500/401/etc
    }

    final status = lastRes?.statusCode ?? 0;
    final body = (lastRes?.body ?? '').trim();
    final hint = body.isEmpty
        ? ''
        : ' | ${body.length > 120 ? body.substring(0, 120) : body}';
    throw 'Failed to load attendance (HTTP $status)$hint';
  }

  _AttendanceResult _parseAttendance(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      return _AttendanceResult(
        summary: const AttendanceSummary(present: 0, absent: 0, total: 0),
        rows: const [],
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw 'Server returned non-JSON response';
    }

    // rows extraction (best effort)
    dynamic list = (decoded is Map
        ? (decoded['data'] ??
              decoded['rows'] ??
              decoded['results'] ??
              decoded['attendance'])
        : decoded);

    if (list is Map) {
      list =
          list['items'] ??
          list['rows'] ??
          list['results'] ??
          list['attendance'];
    }

    final rows = <AttendanceRow>[];
    if (list is List) {
      for (final e in list) {
        rows.add(AttendanceRow.fromAny(e));
      }
    }

    // summary extraction (best effort)
    int toInt(dynamic v) {
      if (v == null) return 0;
      if (v is int) return v;
      if (v is double) return v.round();
      final s = v.toString().replaceAll(RegExp(r'[^0-9\-]'), '');
      return int.tryParse(s) ?? 0;
    }

    int pickInt(Map m, List<String> keys) {
      for (final k in keys) {
        if (m.containsKey(k) && m[k] != null) return toInt(m[k]);
      }
      return 0;
    }

    AttendanceSummary summary = const AttendanceSummary(
      present: 0,
      absent: 0,
      total: 0,
    );
    if (decoded is Map) {
      final m = Map<String, dynamic>.from(decoded);

      // common places
      final sumObj = (m['summary'] is Map)
          ? Map<String, dynamic>.from(m['summary'])
          : (m['data'] is Map && (m['data'] as Map)['summary'] is Map)
          ? Map<String, dynamic>.from((m['data'] as Map)['summary'])
          : null;

      if (sumObj != null) {
        final present = pickInt(sumObj, ['present', 'presentCount', 'p']);
        final absent = pickInt(sumObj, ['absent', 'absentCount', 'a']);
        final total = pickInt(sumObj, ['total', 'totalCount', 't']);
        summary = AttendanceSummary(
          present: present,
          absent: absent,
          total: total,
        );
      } else {
        // derive from rows if possible
        int p = 0, a = 0;
        for (final r in rows) {
          final s = r.status.toLowerCase();
          if (s.contains('absent'))
            a++;
          else
            p++;
        }
        summary = AttendanceSummary(
          present: p,
          absent: a,
          total: rows.isEmpty ? 0 : (p + a),
        );
      }
    }

    return _AttendanceResult(summary: summary, rows: rows);
  }

  Color _statusColor(String status) {
    final s = status.toLowerCase().trim();
    if (s.contains('absent')) return const Color(0xFFEF4444);
    if (s.contains('late')) return const Color(0xFFF97316);
    return const Color(0xFF22C55E); // present/default
  }

  String _prettyStatus(String status) {
    final s = status.trim();
    if (s.isEmpty) return 'Present';
    return s[0].toUpperCase() + s.substring(1);
  }

  void _openDetail(AttendanceRow r) {
    final badgeColor = _statusColor(r.status);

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
                      color: const Color(0xFF16A34A).withOpacity(0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF16A34A).withOpacity(0.20),
                      ),
                    ),
                    child: const Icon(
                      Icons.fact_check_rounded,
                      color: Color(0xFF16A34A),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      r.subject.trim().isEmpty ? 'Attendance' : r.subject,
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
                      _prettyStatus(r.status),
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
                      r.date.trim().isEmpty ? '—' : r.date,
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
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  (r.remark.trim().isEmpty) ? 'No remarks.' : r.remark,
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
    final percent = _summary.percent;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        title: const Text('Attendance'),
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

            // Summary row (same style cards)
            Row(
              children: [
                Expanded(
                  child: _summaryCard(
                    icon: Icons.check_circle_rounded,
                    label: 'Present',
                    value: _loading ? '—' : _summary.present.toString(),
                    color: const Color(0xFF22C55E),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _summaryCard(
                    icon: Icons.cancel_rounded,
                    label: 'Absent',
                    value: _loading ? '—' : _summary.absent.toString(),
                    color: const Color(0xFFEF4444),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _summaryWideCard(percent: percent),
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

            Text(
              'Recent Records',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 10),

            if (_loading) ...[
              _cardSkeleton(),
              _cardSkeleton(),
              _cardSkeleton(),
            ] else if (_rows.isEmpty) ...[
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
                        color: const Color(0xFF16A34A).withOpacity(0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.info_outline_rounded,
                        color: Color(0xFF16A34A),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'No attendance records found.',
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
              ..._rows.map((r) => _rowCard(r)),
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
            ],

            const SizedBox(height: 16),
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
              color: const Color(0xFF16A34A).withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF16A34A).withOpacity(0.20),
              ),
            ),
            child: const Icon(
              Icons.fact_check_rounded,
              color: Color(0xFF16A34A),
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

  Widget _summaryCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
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
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withOpacity(0.20)),
            ),
            child: Icon(icon, color: color),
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
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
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

  Widget _summaryWideCard({required double percent}) {
    final p = _loading ? '—' : '${percent.toStringAsFixed(0)}%';
    final total = _loading ? '—' : _summary.total.toString();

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
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB).withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF2563EB).withOpacity(0.20),
              ),
            ),
            child: const Icon(
              Icons.pie_chart_rounded,
              color: Color(0xFF2563EB),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly Attendance',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      p,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Total: $total',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowCard(AttendanceRow r) {
    final badgeColor = _statusColor(r.status);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openDetail(r),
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
                color: badgeColor.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: badgeColor.withOpacity(0.18)),
              ),
              child: Icon(
                r.status.toLowerCase().contains('absent')
                    ? Icons.cancel_rounded
                    : Icons.check_circle_rounded,
                color: badgeColor,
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
                          r.subject.trim().isEmpty ? '—' : r.subject,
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
                          _prettyStatus(r.status),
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
                    r.date.trim().isEmpty ? 'Tap to view details' : r.date,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w800,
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

class _AttendanceResult {
  final AttendanceSummary summary;
  final List<AttendanceRow> rows;

  _AttendanceResult({required this.summary, required this.rows});
}
