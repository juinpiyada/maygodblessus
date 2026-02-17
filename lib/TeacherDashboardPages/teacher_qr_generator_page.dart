// ✅ Teacher QR Generator Page
// ✅ Generates QR codes with data from 3 APIs

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:http/http.dart' as http;
import '../core/config/api_endpoints.dart';

class TeacherQrGeneratorPage extends StatefulWidget {
  final String teacherId;
  const TeacherQrGeneratorPage({super.key, required this.teacherId});

  @override
  State<TeacherQrGeneratorPage> createState() => _TeacherQrGeneratorPageState();
}

class _TeacherQrGeneratorPageState extends State<TeacherQrGeneratorPage> {
  bool _loading = false;
  String? _error;
  String? _selectedClass;
  bool _isQrGenerated = false;
  String _qrData = '';

  // Store all API data
  Map<String, dynamic> _allData = {
    'teacher': {},
    'routines': [],
    'students': [],
  };

  List<String> _classList = [];

  @override
  void initState() {
    super.initState();
    _fetchAllData();
  }

  Future<void> _fetchAllData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        http.get(Uri.parse('${ApiEndpoints.baseUrl}/api/teacher')),
        http.get(Uri.parse('${ApiEndpoints.baseUrl}/api/daily-routine')),
        http.get(Uri.parse('${ApiEndpoints.baseUrl}/api/student/list')),
      ]);

      if (!mounted) return;

      final teacherResp = results[0];
      final routineResp = results[1];
      final studentResp = results[2];

      Map<String, dynamic> teacherData = {};
      List<Map<String, dynamic>> routines = [];
      List<Map<String, dynamic>> students = [];

      // Parse teacher data
      if (teacherResp.statusCode == 200) {
        final parsed = jsonDecode(teacherResp.body);
        if (parsed is List && parsed.isNotEmpty) {
          teacherData = Map<String, dynamic>.from(parsed[0] as Map);
        } else if (parsed is Map) {
          teacherData = Map<String, dynamic>.from(parsed);
        }
      }

      // Parse routine data
      if (routineResp.statusCode == 200) {
        final parsed = jsonDecode(routineResp.body);
        if (parsed is Map && parsed['routines'] != null) {
          routines = (parsed['routines'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        } else if (parsed is List) {
          routines = parsed
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      }

      // Parse student data
      if (studentResp.statusCode == 200) {
        final parsed = jsonDecode(studentResp.body);
        if (parsed is Map && parsed['students'] != null) {
          students = (parsed['students'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        } else if (parsed is List) {
          students = parsed
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      }

      setState(() {
        _allData = {
          'teacher': teacherData,
          'routines': routines,
          'students': students,
        };

        // Extract unique classes from routines
        final Set<String> classes = {};
        for (var routine in routines) {
          final semester = routine['stu_curr_semester'] ?? '';
          final section = routine['stu_section'] ?? '';
          if (semester.toString().isNotEmpty) {
            final className = section.toString().isNotEmpty
                ? 'Semester $semester - Section $section'
                : 'Semester $semester';
            classes.add(className);
          }
        }
        _classList = classes.toList();

        if (_classList.isNotEmpty) {
          _selectedClass = _classList.first;
        }

        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load data: $e';
        _loading = false;
      });
    }
  }

  void _generateQrCode() {
    if (_selectedClass == null) return;

    final now = DateTime.now();
    final teacherData = _allData['teacher'] as Map<String, dynamic>;
    final routines = _allData['routines'] as List;
    final students = _allData['students'] as List;

    // Find routines for selected class
    final classRoutines = routines.where((r) {
      final semester = r['stu_curr_semester'] ?? '';
      final section = r['stu_section'] ?? '';
      final className = section.toString().isNotEmpty
          ? 'Semester $semester - Section $section'
          : 'Semester $semester';
      return className == _selectedClass;
    }).toList();

    // Build comprehensive QR payload
    final qrPayload = {
      'type': 'attendance_qr',
      'sessionId': '${widget.teacherId}_${now.millisecondsSinceEpoch}',
      'timestamp': now.toIso8601String(),
      'validUntil': now.add(const Duration(hours: 2)).toIso8601String(),

      // Teacher data with exact field names from API
      'teacher': {
        'teacherid': teacherData['teacherid'],
        'teacheruserid': teacherData['teacheruserid'],
        'teachername': teacherData['teachername'],
        'teacherdesig': teacherData['teacherdesig'],
        'teacher_dept_id': teacherData['teacher_dept_id'],
        'teachermob1': teacherData['teachermob1'],
        'teacheremailid': teacherData['teacheremailid'],
      },

      // Class/routine data
      'class': {
        'selectedClass': _selectedClass,
        'routines': classRoutines
            .map(
              (r) => {
                'routineid': r['routineid'],
                'drdayofweek': r['drdayofweek'],
                'drslot': r['drslot'],
                'drfrom': r['drfrom'],
                'drto': r['drto'],
                'drclassroomid': r['drclassroomid'],
                'drsubjid': r['drsubjid'],
                'stu_curr_semester': r['stu_curr_semester'],
                'stu_section': r['stu_section'],
              },
            )
            .toList(),
      },

      // Student stats
      'students': {
        'totalStudents': students.length,
        'studentsList': students
            .map(
              (s) => {
                'stuid': s['stuid'],
                'stuname': s['stuname'],
                'stu_enrollmentnumber': s['stu_enrollmentnumber'],
                'stu_rollnumber': s['stu_rollnumber'],
                'stu_curr_semester': s['stu_curr_semester'],
                'stu_section': s['stu_section'],
              },
            )
            .toList(),
      },

      // Complete data blob
      'fullData': _allData,
    };

    setState(() {
      _qrData = jsonEncode(qrPayload);
      _isQrGenerated = true;
    });

    print('✅ QR Code Generated:');
    print(_qrData);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2563EB),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'QR Code Generator',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loading ? null : _fetchAllData,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // Info Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF3B82F6)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.qr_code_2,
                          color: Colors.white,
                          size: 40,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'QR Code Generator',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Teacher: ${(_allData['teacher'] as Map)['teachername'] ?? widget.teacherId}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Main QR Card
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        if (_error != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  color: Colors.red.shade700,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: TextStyle(
                                      color: Colors.red.shade700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],

                        // Stats Row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _statBox(
                              'Classes',
                              _classList.length.toString(),
                              Icons.class_,
                              const Color(0xFF2563EB),
                            ),
                            _statBox(
                              'Students',
                              (_allData['students'] as List).length.toString(),
                              Icons.people,
                              const Color(0xFF22C55E),
                            ),
                            _statBox(
                              'Routines',
                              (_allData['routines'] as List).length.toString(),
                              Icons.schedule,
                              const Color(0xFFF97316),
                            ),
                          ],
                        ),

                        const SizedBox(height: 24),

                        // Class Dropdown
                        DropdownButtonFormField<String>(
                          value: _selectedClass,
                          decoration: InputDecoration(
                            labelText: 'Select Class',
                            prefixIcon: const Icon(Icons.class_),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: Colors.grey.shade200,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: Color(0xFF2563EB),
                                width: 2,
                              ),
                            ),
                          ),
                          items: _classList.isEmpty
                              ? [
                                  const DropdownMenuItem(
                                    value: null,
                                    child: Text('No classes available'),
                                  ),
                                ]
                              : _classList
                                    .map(
                                      (c) => DropdownMenuItem(
                                        value: c,
                                        child: Text(c),
                                      ),
                                    )
                                    .toList(),
                          onChanged: _classList.isEmpty
                              ? null
                              : (v) => setState(() {
                                  _selectedClass = v;
                                  _isQrGenerated = false;
                                }),
                        ),

                        const SizedBox(height: 24),

                        if (_isQrGenerated && _qrData.isNotEmpty) ...[
                          // Generated QR Code
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFF2563EB),
                                width: 3,
                              ),
                            ),
                            child: QrImageView(
                              data: _qrData,
                              version: QrVersions.auto,
                              size: 280.0,
                              backgroundColor: Colors.white,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: Color(0xFF2563EB),
                              ),
                              dataModuleStyle: const QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.square,
                                color: Color(0xFF1E40AF),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Active Session Indicator
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.green.shade200),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: const BoxDecoration(
                                    color: Colors.green,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  'Session Active - Students can scan now!',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Stop Button
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red.shade50,
                                foregroundColor: Colors.red,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: Colors.red.shade200),
                                ),
                              ),
                              onPressed: () =>
                                  setState(() => _isQrGenerated = false),
                              icon: const Icon(Icons.stop_circle),
                              label: const Text(
                                'Stop Session',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        ] else ...[
                          // Generate Button
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2563EB),
                                foregroundColor: Colors.white,
                                elevation: 4,
                                shadowColor: const Color(
                                  0xFF2563EB,
                                ).withOpacity(0.4),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: _selectedClass == null
                                  ? null
                                  : _generateQrCode,
                              icon: const Icon(Icons.qr_code_2_rounded),
                              label: const Text(
                                'Generate QR Code',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Info Text
                  Text(
                    'QR code includes teacher, class, and student data',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _statBox(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
