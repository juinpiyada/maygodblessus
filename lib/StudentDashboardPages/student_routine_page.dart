// ✅ File: lib/StudentDashboardPages/student_routine_page.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/api_endpoints.dart';

class Api {
  static String get baseUrl => ApiEndpoints.baseUrl;
  static String get apiPrefix => ApiEndpoints.apiPrefix;

  static String join(String base, String path) {
    final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final p = path.startsWith('/') ? path : '/$path';
    return '$b$p';
  }
}

/// ===================== STUDENT ROUTINE PAGE =====================

class StudentRoutinePage extends StatefulWidget {
  final String username;
  final String roleDescription;

  const StudentRoutinePage({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<StudentRoutinePage> createState() => _StudentRoutinePageState();
}

class _StudentRoutinePageState extends State<StudentRoutinePage> {
  bool _loading = true;
  String? _error;

  // raw rows from API
  List<Map<String, dynamic>> _routine = [];

  // grouped by day
  final Map<String, List<Map<String, dynamic>>> _byDay = {};

  // summary
  int _todayCount = 0;
  Map<String, dynamic>? _nextClass;

  // filters
  String _selectedDayFilter = 'Today'; // Today / All

  static const Color _primary = Color(0xFF2563EB);

  static const List<String> _dayOrder = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(_fetchRoutine);
  }

  // -------------------- AUTH --------------------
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

  String _q(String v) => Uri.encodeComponent(v.trim());

  // -------------------- JSON LIST EXTRACTOR --------------------
  List<Map<String, dynamic>> _extractList(dynamic decoded) {
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (decoded is Map) {
      final m = Map<String, dynamic>.from(decoded);

      final data = m['data'];
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      if (data is Map) {
        final dm = Map<String, dynamic>.from(data);
        for (final k in const ['items', 'rows', 'result', 'list']) {
          final v = dm[k];
          if (v is List) {
            return v
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
        }
      }

      for (final k in const ['items', 'rows', 'result', 'list']) {
        final v = m[k];
        if (v is List) {
          return v
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    }
    return [];
  }

  // -------------------- SAFE PICKERS --------------------
  String _pickStr(
    Map<String, dynamic> m,
    List<String> keys, {
    String fallback = '—',
  }) {
    for (final k in keys) {
      final v = m[k];
      if (v != null && v.toString().trim().isNotEmpty)
        return v.toString().trim();
    }
    return fallback;
  }

  int _dayIndex(String day) {
    final d = _normalizeDay(day);
    final i = _dayOrder.indexOf(d);
    return i == -1 ? 999 : i;
  }

  String _normalizeDay(String day) {
    final s = day.trim().toLowerCase();
    if (s.startsWith('mon')) return 'Monday';
    if (s.startsWith('tue')) return 'Tuesday';
    if (s.startsWith('wed')) return 'Wednesday';
    if (s.startsWith('thu')) return 'Thursday';
    if (s.startsWith('fri')) return 'Friday';
    if (s.startsWith('sat')) return 'Saturday';
    if (s.startsWith('sun')) return 'Sunday';
    // if already full
    for (final d in _dayOrder) {
      if (d.toLowerCase() == s) return d;
    }
    return day.isEmpty ? '—' : day;
  }

  int _timeToMinutes(String t) {
    // handles: "10:30", "10:30 AM", "10.30", "1030", "10:30AM"
    var s = t.trim().toUpperCase();
    if (s.isEmpty || s == '—') return 99999;

    s = s.replaceAll('.', ':').replaceAll(' ', '');
    final isPM = s.endsWith('PM');
    final isAM = s.endsWith('AM');
    if (isPM || isAM) s = s.substring(0, s.length - 2);

    // allow "1030"
    if (!s.contains(':') && s.length == 4) {
      s = '${s.substring(0, 2)}:${s.substring(2)}';
    }

    final parts = s.split(':');
    if (parts.length < 2) return 99999;

    int h = int.tryParse(parts[0]) ?? 0;
    int m = int.tryParse(parts[1]) ?? 0;

    if (isPM && h < 12) h += 12;
    if (isAM && h == 12) h = 0;

    return h * 60 + m;
  }

  String _fmtTimeRange(Map<String, dynamic> r) {
    final start = _pickStr(r, [
      'start_time',
      'from_time',
      'time_from',
      'start',
      'from',
      'stime',
    ], fallback: '');
    final end = _pickStr(r, [
      'end_time',
      'to_time',
      'time_to',
      'end',
      'to',
      'etime',
    ], fallback: '');
    if (start.isEmpty || start == '—') return end.isEmpty ? '—' : end;
    if (end.isEmpty || end == '—') return start;
    return '$start - $end';
  }

  // -------------------- API CALL (best-effort endpoints) --------------------
  Future<List<Map<String, dynamic>>> _requestRoutine() async {
    final u = widget.username.trim();
    final p = Api.apiPrefix;

    // ✅ Try common routine endpoints so you don’t get stuck on 404
    final candidates = <String>[
      '$p/routine/student?userid=${_q(u)}',
      '$p/routine/view?userid=${_q(u)}',
      '$p/routine?userid=${_q(u)}',
      '$p/student-routine?userid=${_q(u)}',
      '$p/student/routine?userid=${_q(u)}',
      '$p/daily-routine/student?userid=${_q(u)}',
      '$p/daily-routine/view?userid=${_q(u)}',
      '$p/daily-routine?userid=${_q(u)}',
      '$p/routine/me',
      '$p/student/routine/me',
    ];

    final headers = await _authHeaders();
    http.Response? lastRes;

    for (final path in candidates) {
      final url = Api.join(Api.baseUrl, path);
      try {
        final res = await http
            .get(Uri.parse(url), headers: headers)
            .timeout(const Duration(seconds: 20));
        lastRes = res;

        if (res.statusCode >= 200 && res.statusCode < 300) {
          final decoded = jsonDecode(res.body);
          return _extractList(decoded);
        }

        if (res.statusCode == 404) continue;
        break; // stop on 401/500 etc
      } catch (_) {
        continue;
      }
    }

    final status = lastRes?.statusCode ?? 0;
    final body = (lastRes?.body ?? '').trim();
    final snippet = body.isEmpty
        ? ''
        : ' | ${body.length > 160 ? body.substring(0, 160) : body}';
    throw 'Failed to load routine (HTTP $status)$snippet';
  }

  Future<void> _fetchRoutine() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final list = await _requestRoutine();

      // Normalize + sort
      for (final r in list) {
        // try to normalize day field to "Monday" etc
        final d = _pickStr(r, [
          'day',
          'weekday',
          'week_day',
          'day_name',
        ], fallback: '');
        if (d.isNotEmpty && d != '—') {
          r['_day_norm'] = _normalizeDay(d);
        }
        r['_time_sort'] = _timeToMinutes(
          _pickStr(r, [
            'start_time',
            'from_time',
            'time_from',
            'start',
            'from',
            'stime',
          ]),
        );
      }

      list.sort((a, b) {
        final da = _dayIndex(
          (a['_day_norm'] ??
                  _pickStr(a, ['day', 'weekday', 'week_day', 'day_name']))
              .toString(),
        );
        final db = _dayIndex(
          (b['_day_norm'] ??
                  _pickStr(b, ['day', 'weekday', 'week_day', 'day_name']))
              .toString(),
        );
        if (da != db) return da.compareTo(db);
        final ta = (a['_time_sort'] is int) ? a['_time_sort'] as int : 99999;
        final tb = (b['_time_sort'] is int) ? b['_time_sort'] as int : 99999;
        return ta.compareTo(tb);
      });

      // group by day
      _byDay.clear();
      for (final r in list) {
        final day =
            (r['_day_norm'] ??
                    _pickStr(r, [
                      'day',
                      'weekday',
                      'week_day',
                      'day_name',
                    ], fallback: '—'))
                .toString();
        final dn = _normalizeDay(day);
        _byDay.putIfAbsent(dn, () => []);
        _byDay[dn]!.add(r);
      }

      // summary: today + next class
      final now = DateTime.now();
      final todayName = _dayOrder[now.weekday - 1];
      final todayList = _byDay[todayName] ?? [];
      _todayCount = todayList.length;

      final nowMin = now.hour * 60 + now.minute;
      Map<String, dynamic>? next;
      for (final r in todayList) {
        final stMin = _timeToMinutes(
          _pickStr(r, [
            'start_time',
            'from_time',
            'time_from',
            'start',
            'from',
            'stime',
          ]),
        );
        if (stMin >= nowMin) {
          next = r;
          break;
        }
      }
      _nextClass = next;

      if (!mounted) return;
      setState(() {
        _routine = list;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  // -------------------- UI COMPONENTS (same style) --------------------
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

  Widget _skeletonLine({double h = 10, double? w}) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(999),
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

  Widget _filterChip(String label, bool active, VoidCallback onTap) {
    final c = active ? _primary : Colors.grey.shade700;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? _primary.withOpacity(0.10) : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? _primary.withOpacity(0.20) : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: c),
        ),
      ),
    );
  }

  Color _accentByType(String s) {
    final t = s.toLowerCase();
    if (t.contains('lab')) return const Color(0xFFF97316);
    if (t.contains('practical')) return const Color(0xFFF97316);
    if (t.contains('tutorial')) return const Color(0xFF7C3AED);
    if (t.contains('seminar')) return const Color(0xFF0EA5E9);
    return const Color(0xFF2563EB);
  }

  void _openDetails(Map<String, dynamic> r) {
    final day = _normalizeDay(
      _pickStr(r, ['day', 'weekday', 'week_day', 'day_name'], fallback: '—'),
    );
    final time = _fmtTimeRange(r);

    final subject = _pickStr(r, [
      'subject',
      'subject_name',
      'sub_name',
      'paper',
      'course_subject',
    ], fallback: '—');
    final subjectCode = _pickStr(r, [
      'subject_code',
      'sub_code',
      'paper_code',
      'code',
    ], fallback: '');
    final teacher = _pickStr(r, [
      'teacher',
      'teacher_name',
      'faculty',
      'faculty_name',
    ], fallback: '—');
    final room = _pickStr(r, [
      'room',
      'room_no',
      'classroom',
      'hall',
      'location',
    ], fallback: '—');
    final type = _pickStr(r, [
      'type',
      'class_type',
      'session_type',
    ], fallback: '');

    final c = _accentByType(type.isEmpty ? subject : type);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7F7FB),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                _card(
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: c.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: c.withOpacity(0.18)),
                        ),
                        child: Icon(Icons.calendar_month_rounded, color: c),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              subjectCode.isEmpty
                                  ? subject
                                  : '$subject ($subjectCode)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _chip(day, _primary),
                                _chip(time, const Color(0xFF7C3AED)),
                                if (type.trim().isNotEmpty && type != '—')
                                  _chip(type, c),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                _card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Details',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _detailRow(Icons.person_rounded, 'Teacher', teacher),
                      const SizedBox(height: 8),
                      _detailRow(Icons.location_on_rounded, 'Room', room),
                      const SizedBox(height: 8),
                      _detailRow(
                        Icons.info_outline_rounded,
                        'Extra',
                        _pickStr(r, [
                          'remarks',
                          'note',
                          'description',
                        ], fallback: '—'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: Colors.grey.shade800, size: 18),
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
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _routineTile(Map<String, dynamic> r) {
    final subject = _pickStr(r, [
      'subject',
      'subject_name',
      'sub_name',
      'paper',
      'course_subject',
    ], fallback: '—');
    final subjectCode = _pickStr(r, [
      'subject_code',
      'sub_code',
      'paper_code',
      'code',
    ], fallback: '');
    final teacher = _pickStr(r, [
      'teacher',
      'teacher_name',
      'faculty',
      'faculty_name',
    ], fallback: '—');
    final room = _pickStr(r, [
      'room',
      'room_no',
      'classroom',
      'hall',
      'location',
    ], fallback: '—');
    final type = _pickStr(r, [
      'type',
      'class_type',
      'session_type',
    ], fallback: '');
    final time = _fmtTimeRange(r);

    final c = _accentByType(type.isEmpty ? subject : type);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openDetails(r),
      child: _card(
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: c.withOpacity(0.10),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.withOpacity(0.18)),
              ),
              child: Icon(Icons.menu_book_rounded, color: c),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subjectCode.isEmpty ? subject : '$subject ($subjectCode)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$time  •  $room',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Teacher: $teacher',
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
            const SizedBox(width: 10),
            if (type.trim().isNotEmpty && type != '—')
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: c.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.withOpacity(0.18)),
                ),
                child: Text(
                  type.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    color: c,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              )
            else
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade500),
          ],
        ),
      ),
    );
  }

  // -------------------- BUILD --------------------
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayName = _dayOrder[now.weekday - 1];

    // build day keys in order
    final dayKeys = _byDay.keys.toList()
      ..sort((a, b) => _dayIndex(a).compareTo(_dayIndex(b)));

    final visibleDays = _selectedDayFilter == 'Today'
        ? (dayKeys.contains(todayName) ? [todayName] : <String>[])
        : dayKeys;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        title: const Text('Routine'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _fetchRoutine,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchRoutine,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Top summary card
            _card(
              child: _loading
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _skeletonLine(h: 14, w: 160),
                        const SizedBox(height: 10),
                        _skeletonLine(h: 10, w: 220),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: _skeletonLine(h: 28)),
                            const SizedBox(width: 10),
                            Expanded(child: _skeletonLine(h: 28)),
                          ],
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'T',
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
                              const Text(
                                'Today & Next Class',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Tap a class to see full details',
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
                                  _chip('Today: $todayName', _primary),
                                  _chip(
                                    'Classes: $_todayCount',
                                    const Color(0xFF22C55E),
                                  ),
                                  _chip(
                                    _nextClass == null
                                        ? 'Next: —'
                                        : 'Next: ${_fmtTimeRange(_nextClass!)}',
                                    const Color(0xFFF97316),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 12),

            // filter chips
            Row(
              children: [
                _filterChip('Today', _selectedDayFilter == 'Today', () {
                  setState(() => _selectedDayFilter = 'Today');
                }),
                const SizedBox(width: 10),
                _filterChip('All Week', _selectedDayFilter == 'All', () {
                  setState(() => _selectedDayFilter = 'All');
                }),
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

            if (_loading) ...[
              _card(child: _skeletonLine(h: 14, w: 220)),
              const SizedBox(height: 10),
              _card(child: _skeletonLine(h: 14, w: 200)),
              const SizedBox(height: 10),
              _card(child: _skeletonLine(h: 14, w: 240)),
            ] else if (_routine.isEmpty) ...[
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'No routine found',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Your API did not return any routine records for this user.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (visibleDays.isEmpty) ...[
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No classes for $todayName',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Switch to “All Week” to see the full routine.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              for (final day in visibleDays) ...[
                Row(
                  children: [
                    Text(
                      day,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Colors.grey.shade900,
                      ),
                    ),
                    const Spacer(),
                    _chip(
                      '${(_byDay[day] ?? []).length} classes',
                      const Color(0xFF0EA5E9),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: (_byDay[day] ?? []).length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _routineTile((_byDay[day] ?? [])[i]),
                ),
                const SizedBox(height: 16),
              ],
            ],

            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
