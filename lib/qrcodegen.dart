import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(
    MaterialApp(
      home: const QRHomePage(),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        colorSchemeSeed: const Color(0xFF2563EB),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E1E1E),
          foregroundColor: Colors.white,
        ),
        cardColor: const Color(0xFF1E1E1E),
        dividerColor: Colors.grey.shade800,
        dialogBackgroundColor: const Color(0xFF1E1E1E),
        inputDecorationTheme: InputDecorationTheme(
          fillColor: const Color(0xFF2C2C2C),
          filled: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          hintStyle: TextStyle(color: Colors.grey.shade500),
          labelStyle: const TextStyle(color: Colors.white70),
        ),
      ),
    ),
  );
}

// ============================
// ROUTINE MODEL
// ============================
class RoutineModel {
  final int routineId;
  final String dayOfWeek;
  final String slot;
  final String subjectId;
  final String startTime;
  final String endTime;
  final String classroomId;
  final String teacherId;
  final String semester;
  final String section;

  RoutineModel({
    required this.routineId,
    required this.dayOfWeek,
    required this.slot,
    required this.subjectId,
    required this.startTime,
    required this.endTime,
    required this.classroomId,
    required this.teacherId,
    required this.semester,
    required this.section,
  });

  factory RoutineModel.fromJson(Map<String, dynamic> json) {
    return RoutineModel(
      routineId: (json['routineid'] ?? 0) is int
          ? (json['routineid'] ?? 0)
          : int.tryParse("${json['routineid']}") ?? 0,
      dayOfWeek: json['drdayofweek']?.toString() ?? '',
      slot: json['drslot']?.toString() ?? '',
      subjectId: json['drsubjid']?.toString() ?? '',
      startTime: json['drfrom']?.toString() ?? '',
      endTime: json['drto']?.toString() ?? '',
      classroomId: json['drclassroomid']?.toString() ?? '',
      teacherId: json['drclassteacherid']?.toString() ?? '',
      semester: json['stu_curr_semester']?.toString() ?? '',
      section: json['stu_section']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'routineid': routineId,
      'drdayofweek': dayOfWeek,
      'drslot': slot,
      'drsubjid': subjectId,
      'drfrom': startTime,
      'drto': endTime,
      'drclassroomid': classroomId,
      'drclassteacherid': teacherId,
      'stu_curr_semester': semester,
      'stu_section': section,
    };
  }
}

// ============================
// STUDENT MODEL
// ============================
class StudentModel {
  final String id;
  final String name;
  final String semester;
  final String section;

  StudentModel({
    required this.id,
    required this.name,
    required this.semester,
    required this.section,
  });

  factory StudentModel.fromJson(Map<String, dynamic> json) {
    return StudentModel(
      id: json['stuid']?.toString() ?? 
          json['student_id']?.toString() ?? 
          json['id']?.toString() ?? '',
      name: json['stuname']?.toString() ?? 
            json['student_name']?.toString() ?? 
            json['name']?.toString() ?? '',
      semester: json['stu_curr_semester']?.toString() ?? '',
      section: json['stu_section']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toSummaryJson() {
    return {
      'id': id,
      'name': name,
    };
  }
}

// ============================
// HOME PAGE
// ============================
class QRHomePage extends StatefulWidget {
  const QRHomePage({super.key});

  @override
  State<QRHomePage> createState() => _QRHomePageState();
}

class _QRHomePageState extends State<QRHomePage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [const DynamicQRCodePage(), const QRScanPage()];

    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: const Color(0xFF1E1E1E),
        indicatorColor: const Color(0xFF2563EB).withOpacity(0.3),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.qr_code_2_rounded, color: Colors.white70),
            label: "Generate",
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_rounded, color: Colors.white70),
            label: "Scan",
          ),
        ],
      ),
    );
  }
}

// ============================
// GENERATE QR (Teacher Dashboard Dark Style)
// ============================
class DynamicQRCodePage extends StatefulWidget {
  const DynamicQRCodePage({super.key});

  @override
  State<DynamicQRCodePage> createState() => _DynamicQRCodePageState();
}

class _DynamicQRCodePageState extends State<DynamicQRCodePage>
    with TickerProviderStateMixin {
  // Animations
  late final AnimationController _controller;
  late final Animation<double> _fadeHeader;
  late final Animation<double> _fadeBody;
  late final Animation<Offset> _slideHeader;
  late final Animation<Offset> _slideBody;

  List<RoutineModel> routines = [];
  List<StudentModel> allStudents = [];
  List<StudentModel> filteredStudents = [];
  
  RoutineModel? selectedRoutine;
  bool isLoading = false;
  String? errorMessage;

  // API URLs
  final String routineApiUrl = "https://powerrangers-spd.onrender.com/api/daily-routine";
  final String studentApiUrl = "https://powerrangers-spd.onrender.com/api/student/list";

  @override
  void initState() {
    super.initState();
    
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _fadeHeader = CurvedAnimation(parent: _controller, curve: const Interval(0.0, 0.35, curve: Curves.easeOut));
    _fadeBody = CurvedAnimation(parent: _controller, curve: const Interval(0.25, 1.0, curve: Curves.easeOut));
    _slideHeader = Tween<Offset>(begin: const Offset(0, -0.04), end: Offset.zero).animate(_fadeHeader);
    _slideBody = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(_fadeBody);

    _controller.forward();
    fetchAllData();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> fetchAllData() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final results = await Future.wait([
        http.get(Uri.parse(routineApiUrl)).timeout(const Duration(seconds: 10)),
        http.get(Uri.parse(studentApiUrl)).timeout(const Duration(seconds: 10)),
      ]);

      final routineRes = results[0];
      final studentRes = results[1];

      if (routineRes.statusCode == 200) {
        final decoded = jsonDecode(routineRes.body);
        final routinesList = (decoded is Map && decoded["routines"] is List) 
            ? (decoded["routines"] as List) 
            : <dynamic>[];
        routines = routinesList.map((r) => RoutineModel.fromJson(Map<String, dynamic>.from(r as Map))).toList();
      } else {
        throw Exception("Routine API error: ${routineRes.statusCode}");
      }

      if (studentRes.statusCode == 200) {
        final decoded = jsonDecode(studentRes.body);
        List<dynamic> studentsList = [];
        if (decoded is List) {
          studentsList = decoded;
        } else if (decoded is Map && decoded['students'] is List) {
          studentsList = decoded['students'];
        } else if (decoded is Map && decoded['data'] is List) {
          studentsList = decoded['data'];
        }
        allStudents = studentsList.map((s) => StudentModel.fromJson(Map<String, dynamic>.from(s as Map))).toList();
      } else {
        throw Exception("Student API error: ${studentRes.statusCode}");
      }

      if (routines.isNotEmpty) {
        selectedRoutine = routines.first;
        _filterStudents();
      } else {
        errorMessage = "No routines found.";
      }
      
      setState(() => isLoading = false);
    } catch (e) {
      setState(() {
        isLoading = false;
        errorMessage = "Failed to fetch data: $e";
      });
    }
  }

  void _filterStudents() {
    if (selectedRoutine == null) {
      filteredStudents = [];
      return;
    }
    filteredStudents = allStudents.where((student) {
      return student.semester.toLowerCase() == selectedRoutine!.semester.toLowerCase() && 
             student.section.toLowerCase() == selectedRoutine!.section.toLowerCase();
    }).toList();
  }

  String _generateQRData() {
    if (selectedRoutine == null) return '{}';
    final Map<String, dynamic> qrPayload = {
      'routine': selectedRoutine!.toJson(),
      'students': filteredStudents.map((s) => s.toSummaryJson()).toList(),
    };
    return jsonEncode(qrPayload);
  }

  Widget _pill({required IconData icon, required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF3B82F6); // Brighter blue for dark mode
    final r = selectedRoutine;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: SlideTransition(
                position: _slideHeader,
                child: FadeTransition(
                  opacity: _fadeHeader,
                  child: Row(
                    children: [
                      Container(
                        width: 40, height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF22C55E)]),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(Icons.qr_code_2_rounded, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('QR Generator', style: TextStyle(fontSize: 12.5, color: Colors.grey.shade400, fontWeight: FontWeight.w600)),
                            const Text('Class & Student QR', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                          ],
                        ),
                      ),
                      IconButton(onPressed: isLoading ? null : fetchAllData, icon: const Icon(Icons.refresh_rounded, color: Colors.white70), tooltip: 'Refresh'),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FadeTransition(
                  opacity: _fadeHeader,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: primaryColor.withOpacity(0.15), borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified_user_rounded, size: 16, color: primaryColor),
                        const SizedBox(width: 6),
                        Text('Students Loaded: ${allStudents.length}', style: const TextStyle(fontSize: 11, color: primaryColor, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SlideTransition(
                position: _slideBody,
                child: FadeTransition(
                  opacity: _fadeBody,
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator(color: Colors.white))
                      : r == null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 80, height: 80,
                                      decoration: BoxDecoration(color: Colors.red.shade900.withOpacity(0.3), shape: BoxShape.circle),
                                      child: Icon(Icons.error_outline_rounded, size: 40, color: Colors.red.shade300),
                                    ),
                                    const SizedBox(height: 20),
                                    const Text("No Routine Data", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                                    const SizedBox(height: 8),
                                    if (errorMessage != null)
                                      Text(errorMessage!, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
                                    const SizedBox(height: 20),
                                    ElevatedButton.icon(
                                      onPressed: fetchAllData,
                                      icon: const Icon(Icons.refresh_rounded), label: const Text("Retry"),
                                      style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: fetchAllData,
                              backgroundColor: const Color(0xFF1E1E1E),
                              color: primaryColor,
                              child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 10, runSpacing: 10,
                                      children: [
                                        _pill(icon: Icons.schedule_rounded, label: '${routines.length} Routines', color: const Color(0xFF3B82F6)),
                                        _pill(icon: Icons.calendar_today_rounded, label: r.dayOfWeek, color: const Color(0xFF22C55E)),
                                        _pill(icon: Icons.people_alt_rounded, label: '${filteredStudents.length} Mapped', color: const Color(0xFF8B5CF6)),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    
                                    if (errorMessage != null) ...[
                                      Container(
                                        width: double.infinity, padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(color: Colors.orange.shade900.withOpacity(0.15), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.orange.withOpacity(0.25))),
                                        child: Row(
                                          children: [
                                            Icon(Icons.info_outline_rounded, color: Colors.orange.shade300, size: 20),
                                            const SizedBox(width: 8),
                                            Expanded(child: Text(errorMessage!, style: TextStyle(color: Colors.orange.shade200, fontSize: 12, fontWeight: FontWeight.w600))),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    
                                    const Text('Select Routine', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                      decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade800)),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<RoutineModel>(
                                          value: selectedRoutine, isExpanded: true,
                                          dropdownColor: const Color(0xFF1E1E1E),
                                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                          items: routines.map((routine) {
                                            return DropdownMenuItem(
                                              value: routine,
                                              child: Text('${routine.dayOfWeek} - ${routine.slot} (Sem ${routine.semester} Sec ${routine.section})'),
                                            );
                                          }).toList(),
                                          onChanged: (value) => setState(() { selectedRoutine = value; _filterStudents(); }),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    
                                    Container(
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.grey.shade800),
                                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 16, offset: const Offset(0, 10))],
                                      ),
                                      padding: const EdgeInsets.all(20),
                                      child: Column(
                                        children: [
                                          const Text('Generated QR Code', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                                          const SizedBox(height: 4),
                                          Text('Contains Routine & ${filteredStudents.length} Students', style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
                                          const SizedBox(height: 20),
                                          Container(
                                            padding: const EdgeInsets.all(16),
                                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: primaryColor, width: 3)),
                                            child: QrImageView(
                                              data: _generateQRData(), version: QrVersions.auto, size: 260.0, backgroundColor: Colors.white,
                                              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF2563EB)),
                                              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF1E40AF)),
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          SizedBox(
                                            width: double.infinity,
                                            child: OutlinedButton.icon(
                                              onPressed: () async {
                                                await Clipboard.setData(ClipboardData(text: _generateQRData()));
                                                if (!mounted) return;
                                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("QR data copied!"), duration: Duration(milliseconds: 700)));
                                              },
                                              icon: const Icon(Icons.copy_rounded), label: const Text("Copy JSON Data"),
                                              style: OutlinedButton.styleFrom(foregroundColor: primaryColor, side: BorderSide(color: primaryColor.withOpacity(0.5))),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    
                                    const Text('Routine Details', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.grey.shade800)),
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        children: [
                                          _detailRow(Icons.calendar_month_rounded, "Day", r.dayOfWeek, const Color(0xFF3B82F6)),
                                          const Divider(height: 24, color: Colors.grey),
                                          _detailRow(Icons.access_time_rounded, "Time", "${r.startTime.substring(0, 5)} - ${r.endTime.substring(0, 5)}", const Color(0xFFF97316)),
                                          const Divider(height: 24, color: Colors.grey),
                                          _detailRow(Icons.class_rounded, "Class", "Sem ${r.semester} - Sec ${r.section}", const Color(0xFF8B5CF6)),
                                          const Divider(height: 24, color: Colors.grey),
                                          _detailRow(Icons.meeting_room_rounded, "Classroom", r.classroomId, const Color(0xFF22C55E)),
                                          const Divider(height: 24, color: Colors.grey),
                                          _detailRow(Icons.person_rounded, "Teacher ID", r.teacherId, const Color(0xFF6366F1)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text('Tip: QR now includes Student List for validation.', style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.w600)),
                                  ],
                                ),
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

  Widget _detailRow(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Container(
          width: 40, height: 40, alignment: Alignment.center,
          decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withOpacity(0.3))),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: Colors.grey.shade400, fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Colors.white)),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================
// SCAN QR PAGE (DARK MODE)
// ============================
class QRScanPage extends StatefulWidget {
  const QRScanPage({super.key});

  @override
  State<QRScanPage> createState() => _QRScanPageState();
}

class _QRScanPageState extends State<QRScanPage> {
  MobileScannerController? controller;

  String? _localStudentId;
  String? _localStudentName;
  bool _isLoadingSession = true;
  bool _isProcessingAttendance = false;
  bool _isPaused = false;

  @override
  void initState() {
    super.initState();
    _loadSessionData();
  }

  Future<void> _loadSessionData() async {
    final prefs = await SharedPreferences.getInstance();
    _localStudentId = prefs.getString('student_id'); 
    _localStudentName = prefs.getString('student_name');
    
    controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
    
    setState(() => _isLoadingSession = false);
  }

  void _showToast(String message, Color backgroundColor) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _showSetStudentIdDialog() async {
    final TextEditingController idController = TextEditingController(text: _localStudentId);
    final TextEditingController nameController = TextEditingController(text: _localStudentName);
    
    return showDialog(
      context: context, 
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(_localStudentId == null ? "Student Login" : "Update Profile", style: const TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: idController, 
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(hintText: "e.g., STU001", labelText: "Student ID")
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController, 
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(hintText: "e.g., John Doe", labelText: "Full Name")
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
              onPressed: () async {
                if (idController.text.trim().isEmpty) return;
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('student_id', idController.text.trim());
                await prefs.setString('student_name', nameController.text.trim());
                setState(() {
                  _localStudentId = idController.text.trim();
                  _localStudentName = nameController.text.trim();
                });
                if (context.mounted) Navigator.pop(context);
              },
              child: Text(_localStudentId == null ? "Login" : "Save"),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final code = barcodes.first.rawValue;
    if (code == null) return;

    if (_isPaused) return;
    _isPaused = true;
    controller?.stop();

    try {
      final decoded = jsonDecode(code);
      _validateAndPostAttendance(decoded);
    } catch (e) {
      _showToast("Invalid QR Code Format", Colors.red.shade700);
      _resumeScanAfterDelay();
    }
  }

  Future<void> _validateAndPostAttendance(Map<String, dynamic> decodedData) async {
    if (_localStudentId == null || _localStudentId!.isEmpty) {
      _showToast("Please log in first.", Colors.orange.shade700);
      _resumeScanAfterDelay();
      return;
    }

    final routineJson = decodedData['routine'];
    final studentsJson = decodedData['students'] as List<dynamic>?;

    if (routineJson == null || studentsJson == null) {
      _showToast("Invalid QR: Missing class data.", Colors.red.shade700);
      _resumeScanAfterDelay();
      return;
    }

    final routine = RoutineModel.fromJson(Map<String, dynamic>.from(routineJson));
    final students = studentsJson.map((s) => StudentModel.fromJson(Map<String, dynamic>.from(s as Map))).toList();

    bool isStudentInClass = students.any((s) => s.id.toLowerCase() == _localStudentId!.toLowerCase());

    if (!isStudentInClass) {
      _showToast("Validation Failed: You are not in this class.", Colors.red.shade700);
      _resumeScanAfterDelay();
      return;
    }

    setState(() => _isProcessingAttendance = true);
    
    final attendanceUrl = Uri.parse("https://powerrangers-spd.onrender.com/api/cms-student-attendance/add");
    
    final now = DateTime.now();
    final dateStr = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";

    final payload = {
      "stu_name": _localStudentName ?? "Unknown",
      "stu_id": _localStudentId,
      "teacher_id": routine.teacherId,
      "teacher_name": "", 
      "student_sec": routine.section,
      "sem": routine.semester,
      "day": dateStr, 
      "attendance": "Present"
    };

    debugPrint("----- POSTING ATTENDANCE -----");
    debugPrint("Payload: ${jsonEncode(payload)}");

    try {
      final response = await http.post(
        attendanceUrl,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 15));

      debugPrint("Response Status: ${response.statusCode}");

      setState(() => _isProcessingAttendance = false);

      if (response.statusCode == 200 || response.statusCode == 201) {
        _showToast("Attendance submitted successfully!", Colors.green.shade600);
      } else if (response.statusCode == 409) {
        _showToast("Already Marked: Attendance exists.", Colors.orange.shade800);
      } else {
        _showToast("Server Error: ${response.statusCode}", Colors.red.shade700);
      }
    } catch (e) {
      setState(() => _isProcessingAttendance = false);
      debugPrint("Network Error: $e");
      _showToast("Network Error. Check connection.", Colors.red.shade700);
    }
    
    _resumeScanAfterDelay();
  }

  Future<void> _resumeScanAfterDelay() async {
    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    _isPaused = false;
    controller?.start();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: _isLoadingSession 
        ? const Center(child: CircularProgressIndicator(color: Colors.white))
        : Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: const Color(0xFF1E1E1E),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_localStudentId == null ? "Authentication Required" : "Logged in as:", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        Text(
                          _localStudentId == null ? "Not Logged In" : "${_localStudentName ?? 'Unknown'} ($_localStudentId)", 
                          style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14, 
                            color: _localStudentId == null ? Colors.red.shade300 : Colors.white
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _showSetStudentIdDialog, 
                    icon: Icon(_localStudentId == null ? Icons.login : Icons.person),
                    label: Text(_localStudentId == null ? "Login" : "Profile"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _localStudentId == null ? Colors.red.shade700 : Colors.grey.shade800,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                  )
                ],
              ),
            ),
            
            Expanded(
              child: controller == null 
                ? const Center(child: Text("Initializing Camera...", style: TextStyle(color: Colors.white)))
                : Stack(
                    children: [
                      MobileScanner(controller: controller!, onDetect: _onDetect),
                      
                      if (!_isProcessingAttendance && !_isPaused)
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 32.0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              decoration: BoxDecoration(color: Colors.black.withOpacity(0.7), borderRadius: BorderRadius.circular(30)),
                              child: Text(
                                _localStudentId == null ? "Please log in to scan" : "Point camera at Class QR Code",
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),

                      if (_isProcessingAttendance)
                        Container(
                          color: Colors.black54,
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(color: Colors.white),
                                SizedBox(height: 16),
                                Text("Submitting Attendance...", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
            ),
          ],
        ),
    );
  }
}