// ✅ File: lib/StudentDashboardPages/student_results_page.dart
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

class StudentResultsPage extends StatefulWidget {
  final String username;
  final String roleDescription;

  const StudentResultsPage({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<StudentResultsPage> createState() => _StudentResultsPageState();
}

class _StudentResultsPageState extends State<StudentResultsPage> {
  bool _loading = true;
  String? _error;

  List<Map<String, dynamic>> _results = [];

  // derived summary
  int _totalTerms = 0;
  double _latestSgpa = 0;
  double _cgpa = 0;
  int _backlogs = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(_fetchResults);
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

  double _toDouble(dynamic v) {
    if (v == null) return 0;
    if (v is double) return v;
    if (v is int) return v.toDouble();
    if (v is num) return v.toDouble();
    final s = v.toString().trim();
    final cleaned = s.replaceAll(RegExp(r'[^0-9\.\-]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    final s = v.toString().trim();
    final cleaned = s.replaceAll(RegExp(r'[^0-9\-]'), '');
    return int.tryParse(cleaned) ?? 0;
  }

  bool _isFailOrBacklog(dynamic status) {
    final s = (status ?? '').toString().toLowerCase();
    if (s.contains('fail') || s.contains('backlog') || s.contains('arrear'))
      return true;
    return false;
  }

  List<Map<String, dynamic>> _extractList(dynamic decoded) {
    // Accept many common payload shapes:
    // {data:[...]}, {data:{items:[...]}}, {items:[...]}, {rows:[...]}, {result:[...]} or direct [...]
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (decoded is Map) {
      final m = Map<String, dynamic>.from(decoded);

      dynamic data = m['data'];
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

  void _computeSummary() {
    _totalTerms = _results.length;

    // latest SGPA: try from first item (if sorted), else max by term/semester if present
    double latestSgpa = 0;
    if (_results.isNotEmpty) {
      latestSgpa = _toDouble(_results.first['sgpa'] ?? _results.first['SGPA']);
      if (latestSgpa == 0 && _results.length > 1) {
        // try find any nonzero sgpa
        for (final r in _results) {
          final v = _toDouble(r['sgpa'] ?? r['SGPA']);
          if (v > 0) {
            latestSgpa = v;
            break;
          }
        }
      }
    }
    _latestSgpa = latestSgpa;

    // CGPA: try any key from any row
    double cgpa = 0;
    for (final r in _results) {
      final v = _toDouble(r['cgpa'] ?? r['CGPA'] ?? r['overall_cgpa']);
      if (v > 0) {
        cgpa = v;
        break;
      }
    }
    _cgpa = cgpa;

    // Backlogs: count rows/subjects flagged as fail/backlog
    int backlogs = 0;
    for (final r in _results) {
      if (_isFailOrBacklog(r['status'] ?? r['result_status'])) backlogs++;

      final subjects = r['subjects'] ?? r['marks'] ?? r['details'];
      if (subjects is List) {
        for (final s in subjects) {
          if (s is Map) {
            final sm = Map<String, dynamic>.from(s);
            if (_isFailOrBacklog(sm['status'] ?? sm['result'])) backlogs++;
            final grade = (sm['grade'] ?? '').toString().toUpperCase();
            if (grade == 'F') backlogs++;
          }
        }
      }
    }
    _backlogs = backlogs;
  }

  Future<List<Map<String, dynamic>>> _requestResults() async {
    final u = widget.username.trim();
    final prefix = Api.apiPrefix;

    // ✅ Try common result endpoints (avoids you getting stuck on 404)
    final candidates = <String>[
      '$prefix/results/view-results?userid=${_q(u)}',
      '$prefix/results/student?userid=${_q(u)}',
      '$prefix/student-results?userid=${_q(u)}',
      '$prefix/student/results?userid=${_q(u)}',
      '$prefix/result/student/$u',
      '$prefix/results/$u',
      '$prefix/results/me',
      '$prefix/student/results/me',
      '$prefix/exam-results?userid=${_q(u)}',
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
          final list = _extractList(decoded);
          return list;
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
    throw 'Failed to load results (HTTP $status)$snippet';
  }

  Future<void> _fetchResults() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final list = await _requestResults();

      // Sort best-effort: latest first by term/semester/year if present
      list.sort((a, b) {
        int ai = _toInt(
          a['semester'] ?? a['sem'] ?? a['term'] ?? a['term_no'] ?? 0,
        );
        int bi = _toInt(
          b['semester'] ?? b['sem'] ?? b['term'] ?? b['term_no'] ?? 0,
        );

        // if both 0, try year
        if (ai == 0 && bi == 0) {
          final ay = _toInt(a['year'] ?? a['acad_year'] ?? 0);
          final by = _toInt(b['year'] ?? b['acad_year'] ?? 0);
          return by.compareTo(ay);
        }
        return bi.compareTo(ai);
      });

      if (!mounted) return;
      setState(() {
        _results = list;
        _computeSummary();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  // ----------------- UI helpers (same style) -----------------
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

  String _pickStr(
    Map<String, dynamic> r,
    List<String> keys, {
    String fallback = '—',
  }) {
    for (final k in keys) {
      final v = r[k];
      if (v != null && v.toString().trim().isNotEmpty)
        return v.toString().trim();
    }
    return fallback;
  }

  String _termTitle(Map<String, dynamic> r) {
    final sem = _pickStr(r, [
      'semester',
      'sem',
      'term',
      'term_no',
    ], fallback: '');
    final year = _pickStr(r, [
      'acad_year',
      'year',
      'academic_year',
    ], fallback: '');
    if (sem.isNotEmpty && sem != '—') {
      if (year.isNotEmpty && year != '—') return 'Semester $sem • $year';
      return 'Semester $sem';
    }
    if (year.isNotEmpty && year != '—') return 'Result • $year';
    return 'Result';
  }

  String _statusText(Map<String, dynamic> r) {
    return _pickStr(r, [
      'status',
      'result_status',
      'final_status',
    ], fallback: '—');
  }

  Color _statusColor(String s) {
    final t = s.toLowerCase();
    if (t.contains('pass') || t.contains('clear'))
      return const Color(0xFF22C55E);
    if (t.contains('fail') || t.contains('backlog') || t.contains('arrear'))
      return const Color(0xFFEF4444);
    if (t.contains('pending') || t.contains('processing'))
      return const Color(0xFFF97316);
    return const Color(0xFF2563EB);
  }

  void _openDetails(Map<String, dynamic> r) {
    final subjects = r['subjects'] ?? r['marks'] ?? r['details'];
    final list = (subjects is List)
        ? subjects
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
        : <Map<String, dynamic>>[];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF7F7FB),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) {
        final status = _statusText(r);
        final sc = _statusColor(status);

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
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: sc.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: sc.withOpacity(0.20)),
                        ),
                        child: Icon(Icons.assessment_rounded, color: sc),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _termTitle(r),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _chip('Status: $status', sc),
                                _chip(
                                  'SGPA: ${_toDouble(r['sgpa'] ?? r['SGPA']).toStringAsFixed(_toDouble(r['sgpa'] ?? r['SGPA']) % 1 == 0 ? 0 : 2)}',
                                  const Color(0xFF7C3AED),
                                ),
                                _chip(
                                  'CGPA: ${_toDouble(r['cgpa'] ?? r['CGPA'] ?? r['overall_cgpa']).toStringAsFixed(_toDouble(r['cgpa'] ?? r['CGPA'] ?? r['overall_cgpa']) % 1 == 0 ? 0 : 2)}',
                                  const Color(0xFF2563EB),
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

                if (list.isEmpty)
                  _card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Subject-wise marks',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'No subject-wise details found in API payload.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final s = list[i];
                        final sub = _pickStr(s, [
                          'subject',
                          'subject_name',
                          'sub_name',
                          'paper',
                        ], fallback: 'Subject');
                        final code = _pickStr(s, [
                          'code',
                          'subject_code',
                          'sub_code',
                          'paper_code',
                        ], fallback: '');
                        final marks = _pickStr(s, [
                          'marks',
                          'score',
                          'total_marks',
                          'obtained',
                        ], fallback: '—');
                        final grade = _pickStr(s, ['grade'], fallback: '—');
                        final st = _pickStr(s, [
                          'status',
                          'result',
                        ], fallback: '');
                        final c = _statusColor(st.isEmpty ? grade : st);

                        return _card(
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: c.withOpacity(0.10),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: c.withOpacity(0.18),
                                  ),
                                ),
                                child: Icon(Icons.menu_book_rounded, color: c),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      code.isEmpty ? sub : '$sub ($code)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Marks: $marks   •   Grade: $grade',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade700,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: c.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: c.withOpacity(0.18),
                                  ),
                                ),
                                child: Text(
                                  (st.isEmpty ? grade : st).toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: c,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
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

  Widget _resultTile(Map<String, dynamic> r) {
    final status = _statusText(r);
    final sc = _statusColor(status);

    final sgpa = _toDouble(r['sgpa'] ?? r['SGPA']);
    final cgpa = _toDouble(r['cgpa'] ?? r['CGPA'] ?? r['overall_cgpa']);
    final published = _pickStr(r, [
      'published_on',
      'publish_date',
      'result_date',
      'date',
    ], fallback: '');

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
                color: sc.withOpacity(0.10),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: sc.withOpacity(0.18)),
              ),
              child: Icon(Icons.assessment_rounded, color: sc),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _termTitle(r),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'SGPA: ${sgpa == 0 ? '—' : sgpa.toStringAsFixed(sgpa % 1 == 0 ? 0 : 2)}   •   CGPA: ${cgpa == 0 ? '—' : cgpa.toStringAsFixed(cgpa % 1 == 0 ? 0 : 2)}'
                    '${published.isEmpty ? '' : '   •   $published'}',
                    maxLines: 2,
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
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: sc.withOpacity(0.08),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: sc.withOpacity(0.18)),
              ),
              child: Text(
                status.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  color: sc,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF2563EB);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        title: const Text('Results'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _fetchResults,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchResults,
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
                              colors: [Color(0xFF2563EB), Color(0xFF22C55E)],
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'R',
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
                                'Result Summary',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Tap any term to view details',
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
                                  _chip('Terms: $_totalTerms', primary),
                                  _chip(
                                    'Latest SGPA: ${_latestSgpa == 0 ? '—' : _latestSgpa.toStringAsFixed(_latestSgpa % 1 == 0 ? 0 : 2)}',
                                    const Color(0xFF7C3AED),
                                  ),
                                  _chip(
                                    'CGPA: ${_cgpa == 0 ? '—' : _cgpa.toStringAsFixed(_cgpa % 1 == 0 ? 0 : 2)}',
                                    const Color(0xFF2563EB),
                                  ),
                                  _chip(
                                    'Backlogs: $_backlogs',
                                    const Color(0xFFEF4444),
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

            // Results list
            if (_loading) ...[
              _card(child: _skeletonLine(h: 14, w: 220)),
              const SizedBox(height: 10),
              _card(child: _skeletonLine(h: 14, w: 200)),
              const SizedBox(height: 10),
              _card(child: _skeletonLine(h: 14, w: 240)),
            ] else if (_results.isEmpty) ...[
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'No results found',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Your API did not return any result records for this user.',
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
              Text(
                'All Terms',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.grey.shade900,
                ),
              ),
              const SizedBox(height: 10),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _results.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _resultTile(_results[i]),
              ),
            ],

            const SizedBox(height: 22),
          ],
        ),
      ),
    );
  }
}
