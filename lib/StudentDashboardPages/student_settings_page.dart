// ✅ File: lib/StudentDashboardPages/student_settings_page.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../login_page.dart';

class StudentSettingsPage extends StatefulWidget {
  final String username;
  final String roleDescription;

  const StudentSettingsPage({
    super.key,
    required this.username,
    required this.roleDescription,
  });

  @override
  State<StudentSettingsPage> createState() => _StudentSettingsPageState();
}

class _StudentSettingsPageState extends State<StudentSettingsPage> {
  static const Color _primary = Color(0xFF2563EB);

  bool _loadingPrefs = true;

  // Settings (stored locally)
  bool _pushNotices = true;
  bool _pushAssignments = true;
  bool _pushResults = true;
  bool _pushAttendance = true;

  bool _useCompactCards = false;
  bool _showPreviewChips = true;

  String _language = 'English';
  String _themeMode = 'System'; // System / Light / Dark
  String _startTab = 'Dashboard'; // Dashboard / Routine / Notices / Attendance

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    setState(() => _loadingPrefs = true);
    try {
      final prefs = await SharedPreferences.getInstance();

      _pushNotices = prefs.getBool('stu_push_notices') ?? true;
      _pushAssignments = prefs.getBool('stu_push_assignments') ?? true;
      _pushResults = prefs.getBool('stu_push_results') ?? true;
      _pushAttendance = prefs.getBool('stu_push_attendance') ?? true;

      _useCompactCards = prefs.getBool('stu_compact_cards') ?? false;
      _showPreviewChips = prefs.getBool('stu_preview_chips') ?? true;

      _language = prefs.getString('stu_language') ?? 'English';
      _themeMode = prefs.getString('stu_theme_mode') ?? 'System';
      _startTab = prefs.getString('stu_start_tab') ?? 'Dashboard';
    } catch (_) {
      // ignore; fall back to defaults
    } finally {
      if (!mounted) return;
      setState(() => _loadingPrefs = false);
    }
  }

  Future<void> _savePref(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) await prefs.setBool(key, value);
    if (value is String) await prefs.setString(key, value);
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 900),
      ),
    );
  }

  // -------------------- UI HELPERS (same style) --------------------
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

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: Colors.grey.shade900,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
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

  Widget _switchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Color color,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withOpacity(0.18)),
              ),
              child: Icon(icon, color: color, size: 18),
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
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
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
            Switch(value: value, onChanged: onChanged, activeColor: _primary),
          ],
        ),
      ),
    );
  }

  Widget _pickerTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withOpacity(0.18)),
              ),
              child: Icon(icon, color: color, size: 18),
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
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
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
            _chip(value, color),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade500),
          ],
        ),
      ),
    );
  }

  Future<void> _bottomPick({
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onPicked,
  }) async {
    await showModalBottomSheet(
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ...options.map((o) {
                  final active = o == selected;
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      Navigator.pop(context);
                      onPicked(o);
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: active
                              ? _primary.withOpacity(0.28)
                              : Colors.grey.shade200,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              o,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: active ? _primary : Colors.grey.shade900,
                              ),
                            ),
                          ),
                          if (active)
                            const Icon(
                              Icons.check_circle_rounded,
                              color: _primary,
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Logout?'),
        content: const Text('Do you want to logout from this device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth');
    await prefs.remove('sessionUser');

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  Future<void> _resetDefaults() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reset settings?'),
        content: const Text(
          'This will restore all student settings to default values.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    setState(() {
      _pushNotices = true;
      _pushAssignments = true;
      _pushResults = true;
      _pushAttendance = true;
      _useCompactCards = false;
      _showPreviewChips = true;
      _language = 'English';
      _themeMode = 'System';
      _startTab = 'Dashboard';
    });

    await _savePref('stu_push_notices', _pushNotices);
    await _savePref('stu_push_assignments', _pushAssignments);
    await _savePref('stu_push_results', _pushResults);
    await _savePref('stu_push_attendance', _pushAttendance);

    await _savePref('stu_compact_cards', _useCompactCards);
    await _savePref('stu_preview_chips', _showPreviewChips);

    await _savePref('stu_language', _language);
    await _savePref('stu_theme_mode', _themeMode);
    await _savePref('stu_start_tab', _startTab);

    _toast('Settings reset to defaults');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Reset',
            onPressed: _loadingPrefs ? null : _resetDefaults,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header card (same style)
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
                          _chip('Local Preferences', _primary),
                          _chip(
                            _loadingPrefs ? 'Loading...' : 'Ready',
                            const Color(0xFF7C3AED),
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

          // Notifications
          _sectionTitle(
            'Notifications',
            subtitle: 'Control which updates you want to receive',
          ),
          const SizedBox(height: 10),

          if (_loadingPrefs) ...[
            _card(
              child: Text(
                'Loading settings...',
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ] else ...[
            _switchTile(
              icon: Icons.campaign_rounded,
              title: 'Notices',
              subtitle: 'Notify me when a new notice is published',
              value: _pushNotices,
              color: const Color(0xFF2563EB),
              onChanged: (v) async {
                setState(() => _pushNotices = v);
                await _savePref('stu_push_notices', v);
                _toast('Saved');
              },
            ),
            const SizedBox(height: 10),
            _switchTile(
              icon: Icons.assignment_rounded,
              title: 'Assignments',
              subtitle: 'Notify me when an assignment is added or updated',
              value: _pushAssignments,
              color: const Color(0xFFF97316),
              onChanged: (v) async {
                setState(() => _pushAssignments = v);
                await _savePref('stu_push_assignments', v);
                _toast('Saved');
              },
            ),
            const SizedBox(height: 10),
            _switchTile(
              icon: Icons.assessment_rounded,
              title: 'Results',
              subtitle: 'Notify me when results are published',
              value: _pushResults,
              color: const Color(0xFF0EA5E9),
              onChanged: (v) async {
                setState(() => _pushResults = v);
                await _savePref('stu_push_results', v);
                _toast('Saved');
              },
            ),
            const SizedBox(height: 10),
            _switchTile(
              icon: Icons.fact_check_rounded,
              title: 'Attendance',
              subtitle: 'Notify me about attendance updates',
              value: _pushAttendance,
              color: const Color(0xFF22C55E),
              onChanged: (v) async {
                setState(() => _pushAttendance = v);
                await _savePref('stu_push_attendance', v);
                _toast('Saved');
              },
            ),
          ],

          const SizedBox(height: 16),

          // Display & UX
          _sectionTitle(
            'Display & UX',
            subtitle: 'Adjust how the dashboard looks and feels',
          ),
          const SizedBox(height: 10),

          if (!_loadingPrefs) ...[
            _switchTile(
              icon: Icons.view_compact_alt_rounded,
              title: 'Compact cards',
              subtitle:
                  'Show tighter cards and spacing (good for small screens)',
              value: _useCompactCards,
              color: const Color(0xFF7C3AED),
              onChanged: (v) async {
                setState(() => _useCompactCards = v);
                await _savePref('stu_compact_cards', v);
                _toast('Saved');
              },
            ),
            const SizedBox(height: 10),
            _switchTile(
              icon: Icons.local_offer_rounded,
              title: 'Preview chips',
              subtitle:
                  'Show small preview chips in pages like routine & notices',
              value: _showPreviewChips,
              color: const Color(0xFF0EA5E9),
              onChanged: (v) async {
                setState(() => _showPreviewChips = v);
                await _savePref('stu_preview_chips', v);
                _toast('Saved');
              },
            ),
            const SizedBox(height: 10),
            _pickerTile(
              icon: Icons.palette_rounded,
              title: 'Theme',
              subtitle: 'Choose system/light/dark mode preference',
              value: _themeMode,
              color: const Color(0xFF334155),
              onTap: () => _bottomPick(
                title: 'Theme Mode',
                options: const ['System', 'Light', 'Dark'],
                selected: _themeMode,
                onPicked: (v) async {
                  setState(() => _themeMode = v);
                  await _savePref('stu_theme_mode', v);
                  _toast('Saved');
                },
              ),
            ),
            const SizedBox(height: 10),
            _pickerTile(
              icon: Icons.language_rounded,
              title: 'Language',
              subtitle: 'Select app language (UI labels)',
              value: _language,
              color: const Color(0xFF2563EB),
              onTap: () => _bottomPick(
                title: 'Language',
                options: const ['English', 'Hindi', 'Bengali'],
                selected: _language,
                onPicked: (v) async {
                  setState(() => _language = v);
                  await _savePref('stu_language', v);
                  _toast('Saved');
                },
              ),
            ),
            const SizedBox(height: 10),
            _pickerTile(
              icon: Icons.home_rounded,
              title: 'Start page',
              subtitle: 'Choose which page opens first after login',
              value: _startTab,
              color: const Color(0xFFF97316),
              onTap: () => _bottomPick(
                title: 'Start Page',
                options: const [
                  'Dashboard',
                  'Routine',
                  'Notices',
                  'Attendance',
                ],
                selected: _startTab,
                onPicked: (v) async {
                  setState(() => _startTab = v);
                  await _savePref('stu_start_tab', v);
                  _toast('Saved');
                },
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Security & Account
          _sectionTitle(
            'Account & Security',
            subtitle: 'Session and device options',
          ),
          const SizedBox(height: 10),

          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Session',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _confirmLogout,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x14EF4444),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0x2EEF4444)),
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
              ],
            ),
          ),

          const SizedBox(height: 16),

          // About
          _sectionTitle('About', subtitle: 'App and build information'),
          const SizedBox(height: 10),

          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Campus One - Student App',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  'Preferences are stored locally on this device.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip('Version: 1.0.0', const Color(0xFF0EA5E9)),
                    _chip('Mode: $_themeMode', const Color(0xFF7C3AED)),
                    _chip('Language: $_language', const Color(0xFF22C55E)),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
        ],
      ),
    );
  }
}
