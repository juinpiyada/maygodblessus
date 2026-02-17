// ✅ File: lib/TeacherDashboardPages/teacher_settings_page.dart
// ✅ UI same as previous TeacherDashboardPages (dashboard style)
// ✅ Settings UI (local only) + Save (stub) + Logout callback hook

import 'package:flutter/material.dart';

class TeacherSettingsPage extends StatefulWidget {
  final String teacherId;
  final String teacherName;
  final String roleDescription;

  // Optional: pass a logout function from dashboard if you want
  final VoidCallback? onLogout;

  const TeacherSettingsPage({
    super.key,
    required this.teacherId,
    required this.teacherName,
    required this.roleDescription,
    this.onLogout,
  });

  @override
  State<TeacherSettingsPage> createState() => _TeacherSettingsPageState();
}

class _TeacherSettingsPageState extends State<TeacherSettingsPage>
    with TickerProviderStateMixin {
  // Animations (same feel)
  late final AnimationController _controller;
  late final Animation<double> _fadeHeader;
  late final Animation<double> _fadeBody;
  late final Animation<Offset> _slideHeader;
  late final Animation<Offset> _slideBody;

  bool _saving = false;
  String? _error;
  String? _success;

  // Settings (local only)
  bool _pushNoti = true;
  bool _emailNoti = false;
  bool _darkMode = false;
  bool _compactCards = false;
  bool _showAttendanceSnapshot = true;

  String _lang = 'English';
  String _homeDefault = 'Dashboard';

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
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });

    // ✅ stub save (plug API/shared_preferences later)
    await Future.delayed(const Duration(milliseconds: 750));

    if (!mounted) return;
    setState(() {
      _saving = false;
      _success = 'Settings saved successfully (UI demo).';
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

  Widget _msgBox({required bool success, required String text}) {
    final color = success ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
    final icon = success ? Icons.check_circle_rounded : Icons.error_rounded;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoBanner() {
    const primary = Color(0xFF2563EB);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [
            primary.withOpacity(0.12),
            const Color(0xFF22C55E).withOpacity(0.08),
          ],
        ),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
      ),
      child: Row(
        children: const [
          Icon(Icons.settings_rounded, color: primary),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              "Teacher Settings • Customize your experience",
              style: TextStyle(
                fontSize: 12.8,
                color: Color(0xFF111827),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required List<Widget> children,
  }) {
    return Container(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: iconColor.withOpacity(0.18)),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _switchTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    Color iconColor = const Color(0xFF2563EB),
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
      ),
      child: SwitchListTile(
        value: value,
        onChanged: _saving ? null : onChanged,
        activeColor: iconColor,
        title: Row(
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
    );
  }

  Widget _dropdownTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    Color iconColor = const Color(0xFF7C3AED),
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ]
              ],
            ),
          ),
          const SizedBox(width: 10),
          DropdownButton<String>(
            value: value,
            underline: const SizedBox.shrink(),
            borderRadius: BorderRadius.circular(14),
            items: items
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: _saving ? null : onChanged,
          ),
        ],
      ),
    );
  }

  Widget _dangerButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: _saving ? null : onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444).withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.18)),
        ),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFFEF4444)),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: Color(0xFFEF4444),
              ),
            ),
            const Spacer(),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade600),
          ],
        ),
      ),
    );
  }

  // ---------- Build ----------
  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2563EB);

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
                          'S',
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
                              'Settings',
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
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.save_rounded),
                        tooltip: 'Save',
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ✅ Role Tag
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
                          'Settings • ${widget.teacherId}',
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
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _infoBanner(),
                        const SizedBox(height: 12),

                        // Top identity card (mini)
                        Container(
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
                                child: Text(
                                  (widget.teacherName.trim().isEmpty
                                          ? 'T'
                                          : widget.teacherName.trim()[0])
                                      .toUpperCase(),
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
                                      widget.teacherName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        _pill(
                                          icon: Icons.badge_rounded,
                                          label: widget.teacherId,
                                          color: const Color(0xFF2563EB),
                                        ),
                                        _pill(
                                          icon: Icons.verified_user_rounded,
                                          label: widget.roleDescription,
                                          color: const Color(0xFF7C3AED),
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
                          _msgBox(success: false, text: _error!),
                          const SizedBox(height: 10),
                        ],
                        if (_success != null) ...[
                          _msgBox(success: true, text: _success!),
                          const SizedBox(height: 10),
                        ],

                        // ✅ Notifications
                        _sectionCard(
                          title: 'Notifications',
                          icon: Icons.notifications_active_rounded,
                          iconColor: const Color(0xFF0EA5E9),
                          children: [
                            _switchTile(
                              icon: Icons.notifications_rounded,
                              title: 'Push Notifications',
                              subtitle: 'Receive alerts for notices & events',
                              value: _pushNoti,
                              iconColor: const Color(0xFF0EA5E9),
                              onChanged: (v) => setState(() => _pushNoti = v),
                            ),
                            _switchTile(
                              icon: Icons.email_rounded,
                              title: 'Email Notifications',
                              subtitle: 'Get updates on your email',
                              value: _emailNoti,
                              iconColor: const Color(0xFF6366F1),
                              onChanged: (v) => setState(() => _emailNoti = v),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // ✅ Appearance
                        _sectionCard(
                          title: 'Appearance',
                          icon: Icons.palette_rounded,
                          iconColor: const Color(0xFF7C3AED),
                          children: [
                            _switchTile(
                              icon: Icons.dark_mode_rounded,
                              title: 'Dark Mode',
                              subtitle: 'UI-only toggle (wire to Theme later)',
                              value: _darkMode,
                              iconColor: const Color(0xFF7C3AED),
                              onChanged: (v) => setState(() => _darkMode = v),
                            ),
                            _switchTile(
                              icon: Icons.view_compact_alt_rounded,
                              title: 'Compact Cards',
                              subtitle: 'Show smaller tiles in dashboard',
                              value: _compactCards,
                              iconColor: const Color(0xFFF97316),
                              onChanged: (v) => setState(() => _compactCards = v),
                            ),
                            _switchTile(
                              icon: Icons.pie_chart_rounded,
                              title: 'Show Attendance Snapshot',
                              subtitle: 'Dashboard attendance pie widgets',
                              value: _showAttendanceSnapshot,
                              iconColor: const Color(0xFF22C55E),
                              onChanged: (v) =>
                                  setState(() => _showAttendanceSnapshot = v),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // ✅ Preferences
                        _sectionCard(
                          title: 'Preferences',
                          icon: Icons.tune_rounded,
                          iconColor: const Color(0xFF2563EB),
                          children: [
                            _dropdownTile(
                              icon: Icons.language_rounded,
                              title: 'Language',
                              subtitle: 'Change app language (UI demo)',
                              iconColor: const Color(0xFF2563EB),
                              value: _lang,
                              items: const ['English', 'Hindi', 'Bengali'],
                              onChanged: (v) {
                                if (v == null) return;
                                setState(() => _lang = v);
                              },
                            ),
                            _dropdownTile(
                              icon: Icons.home_rounded,
                              title: 'Default Home',
                              subtitle: 'Choose landing screen after login',
                              iconColor: const Color(0xFF22C55E),
                              value: _homeDefault,
                              items: const [
                                'Dashboard',
                                'Classes',
                                'Attendance',
                                'Notices',
                                'Profile'
                              ],
                              onChanged: (v) {
                                if (v == null) return;
                                setState(() => _homeDefault = v);
                              },
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // ✅ Save button (same style)
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: _saving ? null : _save,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                              elevation: 10,
                              shadowColor:
                                  const Color(0xFF2563EB).withOpacity(0.25),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: _saving
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Save Settings',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // ✅ Logout (danger)
                        _dangerButton(
                          icon: Icons.logout_rounded,
                          label: 'Logout',
                          onTap: () {
                            if (widget.onLogout != null) {
                              widget.onLogout!();
                            } else {
                              Navigator.of(context).pop(); // fallback
                            }
                          },
                        ),

                        const SizedBox(height: 14),

                        Text(
                          'Note: Currently settings are UI-only. Wire to SharedPreferences/API when ready.',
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
          ],
        ),
      ),
    );
  }
}
