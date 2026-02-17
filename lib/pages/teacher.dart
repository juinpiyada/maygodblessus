import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class TeacherPage extends StatefulWidget {
  const TeacherPage({super.key});

  @override
  State<TeacherPage> createState() => _TeacherPageState();
}

class _TeacherPageState extends State<TeacherPage> {
  // ---- API base ----
  static const String _base = "https://powerrangers-spd.onrender.com/";
  static String _u(String path) => "$_base$path";

  bool _loading = false;
  String? _error;

  List<Map<String, dynamic>> _all = [];
  List<Map<String, dynamic>> _view = [];

  final TextEditingController _searchCtrl = TextEditingController();
  String _deptFilter = "ALL";

  // UI colors
  static const Color _primary = Color(0xFF2563EB);
  static const Color _bg = Color(0xFFF6F7FB);

  @override
  void initState() {
    super.initState();
    _fetchTeachers();
    _searchCtrl.addListener(_applyFilters);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ------------------------ Helpers ------------------------

  String _s(dynamic v, [String fallback = "—"]) {
    final t = (v ?? "").toString().trim();
    return t.isEmpty ? fallback : t;
  }

  double _salary(dynamic row) {
    // backend returns salary AS teachersalary in many endpoints
    final v = row["teachersalary"] ?? row["salary"];
    final n = (v is num) ? v.toDouble() : double.tryParse((v ?? "").toString());
    return n ?? 0;
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r"\s+"))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return "T";
    if (parts.length == 1) return parts[0].substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  List<String> _deptOptionsFromData(List<Map<String, dynamic>> rows) {
    final set = <String>{};
    for (final r in rows) {
      final d = _s(r["teacher_dept_id"], "").trim();
      if (d.isNotEmpty) set.add(d);
    }
    final list = set.toList()..sort();
    return ["ALL", ...list];
  }

  void _applyFilters() {
    final q = _searchCtrl.text.trim().toLowerCase();

    List<Map<String, dynamic>> filtered = _all;

    if (_deptFilter != "ALL") {
      filtered = filtered
          .where((r) => _s(r["teacher_dept_id"], "") == _deptFilter)
          .toList();
    }

    if (q.isNotEmpty) {
      filtered = filtered.where((r) {
        final name = _s(r["teachername"]).toLowerCase();
        final id = _s(r["teacherid"]).toLowerCase();
        final email = _s(r["teacheremailid"]).toLowerCase();
        final uid = _s(r["teacheruserid"]).toLowerCase();
        final mob = _s(r["teachermob1"]).toLowerCase();
        final desig = _s(r["teacherdesig"]).toLowerCase();
        return name.contains(q) ||
            id.contains(q) ||
            email.contains(q) ||
            uid.contains(q) ||
            mob.contains(q) ||
            desig.contains(q);
      }).toList();
    }

    setState(() => _view = filtered);
  }

  void _snack(String msg, {bool ok = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: ok ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
      ),
    );
  }

  // ------------------------ API ------------------------

  Future<void> _fetchTeachers() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await http.get(Uri.parse(_u("/api/teacher")));
      if (res.statusCode != 200) {
        setState(() => _error = "Failed to load teachers (${res.statusCode})");
        return;
      }

      final data = jsonDecode(res.body);
      if (data is! List) {
        setState(() => _error = "Invalid response format");
        return;
      }

      final rows = data
          .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      rows.sort((a, b) {
        final an = _s(a["teachername"], "").toLowerCase();
        final bn = _s(b["teachername"], "").toLowerCase();
        return an.compareTo(bn);
      });

      setState(() {
        _all = rows;
        _view = rows;
      });

      _applyFilters();
    } catch (e) {
      setState(() => _error = "Server error: $e");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String?> _fetchNextId() async {
    try {
      final res = await http.get(Uri.parse(_u("/api/teacher/next-id")));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      return (data is Map) ? (data["nextId"] ?? "").toString() : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _createTeacher(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse(_u("/api/teacher")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(payload),
    );

    if (res.statusCode != 201 && res.statusCode != 200) {
      String msg = "Create failed (${res.statusCode})";
      try {
        final j = jsonDecode(res.body);
        msg = j["error"]?.toString() ?? j["message"]?.toString() ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }
  }

  Future<void> _updateTeacher(String id, Map<String, dynamic> payload) async {
    final res = await http.put(
      Uri.parse(_u("/api/teacher/$id")),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(payload),
    );

    if (res.statusCode != 200) {
      String msg = "Update failed (${res.statusCode})";
      try {
        final j = jsonDecode(res.body);
        msg = j["error"]?.toString() ?? j["message"]?.toString() ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }
  }

  Future<void> _deleteTeacher(String id) async {
    final res = await http.delete(Uri.parse(_u("/api/teacher/$id")));
    if (res.statusCode != 200) {
      String msg = "Delete failed (${res.statusCode})";
      try {
        final j = jsonDecode(res.body);
        msg = j["error"]?.toString() ?? j["message"]?.toString() ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }
  }

  // ------------------------ UI: Dialogs ------------------------

  Future<void> _openAddDialog() async {
    final nextId = await _fetchNextId();

    final formKey = GlobalKey<FormState>();

    final idCtrl = TextEditingController(text: nextId ?? "");
    final uidCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final mob1Ctrl =
        TextEditingController(); // REQUIRED by backend for user creation
    final mob2Ctrl = TextEditingController();
    final desigCtrl = TextEditingController();
    final typeCtrl = TextEditingController();
    final deptCtrl = TextEditingController();
    final acadCtrl = TextEditingController(text: "2025-2026");
    final salaryCtrl = TextEditingController(text: "0");

    bool saving = false;

    await showDialog(
      context: context,
      barrierDismissible: !saving,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setD) {
            return Dialog(
              insetPadding: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white,
                ),
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.person_add_alt_1_rounded,
                              color: _primary,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                "Add Teacher",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: saving
                                  ? null
                                  : () => Navigator.pop(ctx),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        _grid2([
                          _tf(
                            idCtrl,
                            "Teacher ID",
                            icon: Icons.badge_rounded,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? "Required"
                                : null,
                          ),
                          _tf(
                            acadCtrl,
                            "Academic Year",
                            icon: Icons.calendar_month_rounded,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? "Required"
                                : null,
                          ),
                          _tf(
                            uidCtrl,
                            "Teacher User ID (email/user)",
                            icon: Icons.account_circle_rounded,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? "Required"
                                : null,
                          ),
                          _tf(emailCtrl, "Email ID", icon: Icons.email_rounded),
                          _tf(
                            nameCtrl,
                            "Teacher Name",
                            icon: Icons.person_rounded,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? "Required"
                                : null,
                          ),
                          _tf(
                            mob1Ctrl,
                            "Mobile1 (Password)",
                            icon: Icons.lock_rounded,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? "Required"
                                : null,
                          ),
                          _tf(mob2Ctrl, "Mobile2", icon: Icons.phone_rounded),
                          _tf(
                            desigCtrl,
                            "Designation",
                            icon: Icons.work_rounded,
                          ),
                          _tf(typeCtrl, "Type", icon: Icons.category_rounded),
                          _tf(
                            deptCtrl,
                            "Dept ID",
                            icon: Icons.apartment_rounded,
                          ),
                          _tf(
                            salaryCtrl,
                            "Salary",
                            icon: Icons.currency_rupee_rounded,
                            keyboard: TextInputType.number,
                          ),
                        ]),

                        const SizedBox(height: 14),

                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: saving
                                ? null
                                : () async {
                                    if (!formKey.currentState!.validate())
                                      return;

                                    setD(() => saving = true);
                                    try {
                                      final payload = <String, dynamic>{
                                        "teacherid": idCtrl.text.trim(),
                                        "acad_year": acadCtrl.text.trim(),
                                        "teacheruserid": uidCtrl.text.trim(),
                                        "teachername": nameCtrl.text.trim(),
                                        "teacheremailid": emailCtrl.text.trim(),
                                        "teachermob1": mob1Ctrl.text.trim(),
                                        "teachermob2": mob2Ctrl.text.trim(),
                                        "teacherdesig": desigCtrl.text.trim(),
                                        "teachertype": typeCtrl.text.trim(),
                                        "teacher_dept_id": deptCtrl.text.trim(),
                                        // ✅ salary accepted as teachersalary too
                                        "teachersalary": salaryCtrl.text.trim(),
                                        "teachervalid": true,
                                      };

                                      await _createTeacher(payload);
                                      if (!mounted) return;
                                      Navigator.pop(ctx);
                                      _snack("Teacher created successfully");
                                      _fetchTeachers();
                                    } catch (e) {
                                      _snack(
                                        e.toString().replaceFirst(
                                          "Exception: ",
                                          "",
                                        ),
                                        ok: false,
                                      );
                                    } finally {
                                      setD(() => saving = false);
                                    }
                                  },
                            child: saving
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const Text(
                                    "Save Teacher",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14.5,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    idCtrl.dispose();
    uidCtrl.dispose();
    nameCtrl.dispose();
    emailCtrl.dispose();
    mob1Ctrl.dispose();
    mob2Ctrl.dispose();
    desigCtrl.dispose();
    typeCtrl.dispose();
    deptCtrl.dispose();
    acadCtrl.dispose();
    salaryCtrl.dispose();
  }

  Future<void> _openEditDialog(Map<String, dynamic> row) async {
    final formKey = GlobalKey<FormState>();

    final id = _s(row["teacherid"], "");
    final idCtrl = TextEditingController(text: id);
    final uidCtrl = TextEditingController(text: _s(row["teacheruserid"], ""));
    final nameCtrl = TextEditingController(text: _s(row["teachername"], ""));
    final emailCtrl = TextEditingController(
      text: _s(row["teacheremailid"], ""),
    );
    final mob1Ctrl = TextEditingController(text: ""); // keep blank (optional)
    final mob2Ctrl = TextEditingController(text: _s(row["teachermob2"], ""));
    final desigCtrl = TextEditingController(text: _s(row["teacherdesig"], ""));
    final typeCtrl = TextEditingController(text: _s(row["teachertype"], ""));
    final deptCtrl = TextEditingController(
      text: _s(row["teacher_dept_id"], ""),
    );
    final acadCtrl = TextEditingController(
      text: _s(row["acad_year"], "2025-2026"),
    );
    final salaryCtrl = TextEditingController(
      text: _salary(row).toStringAsFixed(0),
    );

    bool saving = false;

    await showDialog(
      context: context,
      barrierDismissible: !saving,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setD) {
            return Dialog(
              insetPadding: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white,
                ),
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.edit_rounded, color: _primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                "Edit Teacher • $id",
                                style: const TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: saving
                                  ? null
                                  : () => Navigator.pop(ctx),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        _grid2([
                          _tf(
                            idCtrl,
                            "Teacher ID",
                            icon: Icons.badge_rounded,
                            enabled: false,
                          ),
                          _tf(
                            acadCtrl,
                            "Academic Year",
                            icon: Icons.calendar_month_rounded,
                          ),
                          _tf(
                            uidCtrl,
                            "Teacher User ID",
                            icon: Icons.account_circle_rounded,
                          ),
                          _tf(emailCtrl, "Email ID", icon: Icons.email_rounded),
                          _tf(
                            nameCtrl,
                            "Teacher Name",
                            icon: Icons.person_rounded,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? "Required"
                                : null,
                          ),
                          _tf(
                            mob1Ctrl,
                            "Mobile1 (Password) - optional",
                            icon: Icons.lock_rounded,
                          ),
                          _tf(mob2Ctrl, "Mobile2", icon: Icons.phone_rounded),
                          _tf(
                            desigCtrl,
                            "Designation",
                            icon: Icons.work_rounded,
                          ),
                          _tf(typeCtrl, "Type", icon: Icons.category_rounded),
                          _tf(
                            deptCtrl,
                            "Dept ID",
                            icon: Icons.apartment_rounded,
                          ),
                          _tf(
                            salaryCtrl,
                            "Salary",
                            icon: Icons.currency_rupee_rounded,
                            keyboard: TextInputType.number,
                          ),
                        ]),

                        const SizedBox(height: 14),

                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: saving
                                ? null
                                : () async {
                                    if (!formKey.currentState!.validate())
                                      return;

                                    setD(() => saving = true);
                                    try {
                                      final payload = <String, dynamic>{
                                        "teacheruserid": uidCtrl.text.trim(),
                                        "acad_year": acadCtrl.text.trim(),
                                        "teachername": nameCtrl.text.trim(),
                                        "teacheremailid": emailCtrl.text.trim(),
                                        "teachermob2": mob2Ctrl.text.trim(),
                                        "teacherdesig": desigCtrl.text.trim(),
                                        "teachertype": typeCtrl.text.trim(),
                                        "teacher_dept_id": deptCtrl.text.trim(),
                                        "teachersalary": salaryCtrl.text.trim(),
                                      };

                                      // only send mob1 if user typed it
                                      final pwd = mob1Ctrl.text.trim();
                                      if (pwd.isNotEmpty) {
                                        payload["teachermob1"] = pwd;
                                      }

                                      await _updateTeacher(id, payload);
                                      if (!mounted) return;
                                      Navigator.pop(ctx);
                                      _snack("Teacher updated");
                                      _fetchTeachers();
                                    } catch (e) {
                                      _snack(
                                        e.toString().replaceFirst(
                                          "Exception: ",
                                          "",
                                        ),
                                        ok: false,
                                      );
                                    } finally {
                                      setD(() => saving = false);
                                    }
                                  },
                            child: saving
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const Text(
                                    "Update Teacher",
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14.5,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    idCtrl.dispose();
    uidCtrl.dispose();
    nameCtrl.dispose();
    emailCtrl.dispose();
    mob1Ctrl.dispose();
    mob2Ctrl.dispose();
    desigCtrl.dispose();
    typeCtrl.dispose();
    deptCtrl.dispose();
    acadCtrl.dispose();
    salaryCtrl.dispose();
  }

  Future<void> _confirmDelete(Map<String, dynamic> row) async {
    final id = _s(row["teacherid"], "");
    final name = _s(row["teachername"], "");
    bool deleting = false;

    await showDialog(
      context: context,
      barrierDismissible: !deleting,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setD) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: const Text("Delete Teacher?"),
              content: Text(
                "This will remove:\n\n$name ($id)\n\nAre you sure?",
              ),
              actions: [
                TextButton(
                  onPressed: deleting ? null : () => Navigator.pop(ctx),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: deleting
                      ? null
                      : () async {
                          setD(() => deleting = true);
                          try {
                            await _deleteTeacher(id);
                            if (!mounted) return;
                            Navigator.pop(ctx);
                            _snack("Teacher deleted");
                            _fetchTeachers();
                          } catch (e) {
                            _snack(
                              e.toString().replaceFirst("Exception: ", ""),
                              ok: false,
                            );
                          } finally {
                            setD(() => deleting = false);
                          }
                        },
                  child: deleting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : const Text("Delete"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ------------------------ UI Widgets ------------------------

  Widget _tf(
    TextEditingController c,
    String label, {
    IconData? icon,
    TextInputType keyboard = TextInputType.text,
    bool enabled = true,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: c,
      enabled: enabled,
      keyboardType: keyboard,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : Icon(icon),
        filled: true,
        fillColor: const Color(0xFFF5F7FF),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.black.withOpacity(0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _grid2(List<Widget> children) {
    // responsive 2-column form grid
    final w = MediaQuery.of(context).size.width;
    final is2 = w >= 760;

    if (!is2) {
      return Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            children[i],
            const SizedBox(height: 12),
          ],
        ],
      );
    }

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final child in children)
          SizedBox(width: (w.clamp(760, 980) - 16 - 12) / 2, child: child),
      ],
    );
  }

  Widget _header() {
    final deptOptions = _deptOptionsFromData(_all);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _primary.withOpacity(0.10),
            const Color(0xFF22C55E).withOpacity(0.06),
          ],
        ),
        border: Border(
          bottom: BorderSide(color: Colors.black.withOpacity(0.06)),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 14,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Icon(Icons.badge_rounded, color: _primary),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Teacher Management",
                      style: TextStyle(
                        fontSize: 18.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      "Search • Add • Edit • Delete • Salary View",
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF6B7280),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: _openAddDialog,
                icon: const Icon(Icons.add_rounded),
                label: const Text("Add"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText:
                        "Search by Name / ID / Email / Mobile / Designation",
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchCtrl.text.trim().isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              _applyFilters();
                            },
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                        color: Colors.black.withOpacity(0.08),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: _primary, width: 1.4),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.black.withOpacity(0.08)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _deptFilter,
                    items: deptOptions
                        .map(
                          (d) => DropdownMenuItem<String>(
                            value: d,
                            child: Text(d == "ALL" ? "All Depts" : "Dept: $d"),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _deptFilter = v);
                      _applyFilters();
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _teacherCard(Map<String, dynamic> r) {
    final id = _s(r["teacherid"]);
    final name = _s(r["teachername"]);
    final email = _s(r["teacheremailid"]);
    final uid = _s(r["teacheruserid"]);
    final desig = _s(r["teacherdesig"]);
    final dept = _s(r["teacher_dept_id"]);
    final mob1 = _s(r["teachermob1"]);
    final acad = _s(r["acad_year"]);
    final sal = _salary(r);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [
                      _primary.withOpacity(0.18),
                      const Color(0xFF22C55E).withOpacity(0.12),
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initials(name),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF111827),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _chip(Icons.badge_rounded, id),
                        _chip(
                          Icons.apartment_rounded,
                          dept == "—" ? "Dept: —" : "Dept: $dept",
                        ),
                        _chip(Icons.calendar_month_rounded, acad),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onSelected: (v) {
                  if (v == "edit") _openEditDialog(r);
                  if (v == "delete") _confirmDelete(r);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: "edit", child: Text("Edit")),
                  PopupMenuItem(value: "delete", child: Text("Delete")),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: Colors.black.withOpacity(0.08)),
          const SizedBox(height: 12),

          _kv("User ID", uid),
          _kv("Email", email),
          _kv("Mobile", mob1),
          _kv("Designation", desig),

          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: _primary.withOpacity(0.06),
              border: Border.all(color: _primary.withOpacity(0.18)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.currency_rupee_rounded,
                  color: _primary,
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Text(
                  "Salary",
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF111827),
                  ),
                ),
                const Spacer(),
                Text(
                  sal.toStringAsFixed(0),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: _primary,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.black.withOpacity(0.65)),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontSize: 12.2, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              k,
              style: const TextStyle(
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(
                color: Color(0xFF111827),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------ Build ------------------------

  @override
  Widget build(BuildContext context) {
    final count = _view.length;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text(
          "Teachers",
          style: TextStyle(
            color: Color(0xFF111827),
            fontWeight: FontWeight.w900,
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF111827)),
        actions: [
          IconButton(
            tooltip: "Refresh",
            onPressed: _fetchTeachers,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          _header(),

          // count bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.black.withOpacity(0.06)),
                  ),
                  child: Text(
                    "Total: $count",
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                const Spacer(),
                if (_loading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
              ],
            ),
          ),

          Expanded(
            child: RefreshIndicator(
              onRefresh: _fetchTeachers,
              child: _error != null
                  ? ListView(
                      children: [
                        const SizedBox(height: 80),
                        Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.black.withOpacity(0.06),
                              ),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.cloud_off_rounded,
                                  size: 46,
                                  color: Color(0xFFDC2626),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  onPressed: _fetchTeachers,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text("Retry"),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _primary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : (_view.isEmpty && !_loading)
                  ? ListView(
                      children: [
                        const SizedBox(height: 90),
                        Center(
                          child: Column(
                            children: [
                              Icon(
                                Icons.people_outline_rounded,
                                size: 56,
                                color: Colors.black.withOpacity(0.35),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                "No teachers found",
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                "Try changing search or filters",
                                style: TextStyle(
                                  color: Colors.black.withOpacity(0.55),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      itemCount: _view.length + 1,
                      itemBuilder: (ctx, i) {
                        if (i == 0) return const SizedBox(height: 4);
                        final r = _view[i - 1];
                        return _teacherCard(r);
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
