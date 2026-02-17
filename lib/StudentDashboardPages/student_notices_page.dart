// ✅ File: lib/StudentDashboardPages/student_notices_page.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../core/config/api_endpoints.dart';

class StudentNoticesPage extends StatefulWidget {
  final String username;
  final String roleDescription;

  const StudentNoticesPage({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<StudentNoticesPage> createState() => _StudentNoticesPageState();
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
class NoticeItem {
  final String id;
  final String title;
  final String message;
  final String dateText;

  NoticeItem({
    required this.id,
    required this.title,
    required this.message,
    required this.dateText,
  });

  factory NoticeItem.fromAny(dynamic raw) {
    final m = (raw is Map) ? raw : <String, dynamic>{};

    String pickStr(List<String> keys, {String def = ''}) {
      for (final k in keys) {
        final v = m[k];
        if (v != null && v.toString().trim().isNotEmpty) return v.toString();
      }
      return def;
    }

    // handle possible keys from backend
    final id = pickStr(['notice_id', 'id', 'noticeid'], def: '');
    final title = pickStr([
      'title',
      'notice_title',
      'subject',
      'heading',
    ], def: 'Notice');
    final msg = pickStr([
      'message',
      'notice',
      'description',
      'details',
      'body',
      'content',
    ], def: '');
    final date = pickStr([
      'created_at',
      'createdAt',
      'notice_date',
      'date',
      'published_on',
      'publishedAt',
    ], def: '');

    return NoticeItem(id: id, title: title, message: msg, dateText: date);
  }
}

class _StudentNoticesPageState extends State<StudentNoticesPage> {
  final ScrollController _scroll = ScrollController();

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  int _page = 1;
  final int _limit = 8;
  bool _hasMore = true;

  final List<NoticeItem> _items = [];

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
      setState(() {
        _error = null;
      });
    }

    try {
      final list = await _requestNotices(page: _page, limit: _limit);

      if (!mounted) return;
      setState(() {
        _items.addAll(list);
        _hasMore = list.length >= _limit; // if got less than limit -> no more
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
      final list = await _requestNotices(page: nextPage, limit: _limit);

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

  /// Tries common endpoints so you don't get 404 easily.
  Future<List<NoticeItem>> _requestNotices({
    required int page,
    required int limit,
  }) async {
    final candidates = <String>[
      '/api/notices/view-notices?page=$page&limit=$limit',
      '/api/notices?page=$page&limit=$limit',
      '/api/notice?page=$page&limit=$limit',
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
        return _parseNotices(res.body);
      }

      // if not found, try next candidate
      if (res.statusCode == 404) continue;

      // for 500/401/etc, stop and show message
      break;
    }

    final status = lastRes?.statusCode ?? 0;
    final body = (lastRes?.body ?? '').trim();
    final hint = body.isEmpty
        ? ''
        : ' | ${body.length > 120 ? body.substring(0, 120) : body}';
    throw 'Failed to load notices (HTTP $status)$hint';
  }

  List<NoticeItem> _parseNotices(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return [];

    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      // if server sent HTML / text
      throw 'Server returned non-JSON response';
    }

    // many possible API formats
    dynamic list = (decoded is Map
        ? (decoded['data'] ??
              decoded['rows'] ??
              decoded['results'] ??
              decoded['notices'])
        : decoded);

    // sometimes: data: {items:[...]}
    if (list is Map) {
      list = list['items'] ?? list['rows'] ?? list['results'];
    }

    if (list is! List) return [];

    return list.map((e) => NoticeItem.fromAny(e)).toList();
  }

  void _openDetail(NoticeItem n) {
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
                      Icons.campaign_rounded,
                      color: Color(0xFF0EA5E9),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      n.title,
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
              if (n.dateText.trim().isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    n.dateText,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  (n.message.trim().isEmpty)
                      ? 'No details available.'
                      : n.message,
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
        title: const Text('Notices'),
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
              _noticeSkeleton(),
              _noticeSkeleton(),
              _noticeSkeleton(),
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
                        'No notices available right now.',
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
              ..._items.map((n) => _noticeCard(n)),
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
            child: const Icon(Icons.campaign_rounded, color: Color(0xFF0EA5E9)),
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

  Widget _noticeCard(NoticeItem n) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openDetail(n),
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
                Icons.notifications_rounded,
                color: Color(0xFF0EA5E9),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    (n.message.trim().isEmpty)
                        ? 'Tap to view details'
                        : n.message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (n.dateText.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      n.dateText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade500,
                        fontWeight: FontWeight.w700,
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

  Widget _noticeSkeleton() {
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
