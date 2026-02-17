import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const PrimeApp());
}

class PrimeApp extends StatelessWidget {
  const PrimeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Prime Attendance',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2563EB),
        scaffoldBackgroundColor: const Color(0xFFF7F7FB),
      ),
      home: const ScannerPage(),
    );
  }
}

// ============================
// MODELS
// ============================
class RoutineModel {
  final String teacherId;
  final String semester;
  final String section;

  RoutineModel({
    required this.teacherId,
    required this.semester,
    required this.section,
  });

  factory RoutineModel.fromJson(Map<String, dynamic> json) {
    return RoutineModel(
      teacherId: json['drclassteacherid']?.toString() ?? '',
      semester: json['stu_curr_semester']?.toString() ?? '',
      section: json['stu_section']?.toString() ?? '',
    );
  }
}

// ============================
// SCANNER PAGE
// ============================
class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key});

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  // Controllers
  MobileScannerController? controller;
  final _idController = TextEditingController();
  final _nameController = TextEditingController();

  // State
  bool isProcessing = false;
  bool isLoading = true;
  bool hasProfile = false;

  // Local Data
  String? studentId;
  String? studentName;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    studentId = prefs.getString('student_id');
    studentName = prefs.getString('student_name');

    if (studentId != null && studentId!.isNotEmpty) {
      hasProfile = true;
      _initScanner();
    }
    
    setState(() {
      isLoading = false;
    });
  }

  void _initScanner() {
    controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
  }

  Future<void> _saveProfile() async {
    if (_idController.text.isEmpty) {
      _showSnackBar("Please enter your Student ID", Colors.red);
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('student_id', _idController.text.trim());
    await prefs.setString('student_name', _nameController.text.trim());

    setState(() {
      studentId = _idController.text.trim();
      studentName = _nameController.text.trim();
      hasProfile = true;
    });

    _initScanner();
  }

  Future<void> _clearProfile() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('student_id');
    await prefs.remove('student_name');

    controller?.dispose();
    controller = null;

    setState(() {
      studentId = null;
      studentName = null;
      hasProfile = false;
      _idController.clear();
      _nameController.clear();
    });
  }

  void _showSnackBar(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(20),
    ));
  }

  void _onDetect(BarcodeCapture capture) {
    if (isProcessing) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null) return;

    isProcessing = true;
    controller?.stop();

    try {
      final data = jsonDecode(raw);
      _sendAttendance(data);
    } catch (e) {
      _showSnackBar("Invalid QR Code Format", Colors.red);
      _resumeScanner();
    }
  }

  Future<void> _sendAttendance(Map<String, dynamic> qrData) async {
    final routineJson = qrData['routine'];
    if (routineJson == null) {
      _showSnackBar("QR Code missing routine data", Colors.red);
      _resumeScanner();
      return;
    }

    final routine = RoutineModel.fromJson(routineJson);

    // Prepare Date
    final now = DateTime.now();
    final date = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";

    // API URL
    final url = Uri.parse("https://powerrangers-spd.onrender.com/cms-student-attendance/add");

    // Payload for 'attended' table
    final payload = {
      "stu_name": studentName ?? studentId, // Fallback to ID if name is empty
      "stu_id": studentId,
      "teacher_id": routine.teacherId,
      "teacher_name": "", // Can be added to QR if needed
      "student_sec": routine.section,
      "sem": routine.semester,
      "day": date,
      "attendance": "Present",
    };

    try {
      final response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201) {
        _showSnackBar("Attendance Submitted Successfully!", Colors.green);
      } else if (response.statusCode == 409) {
        _showSnackBar("Already marked present", Colors.orange);
      } else {
        _showSnackBar("Server Error: ${response.statusCode}", Colors.red);
      }
    } catch (e) {
      _showSnackBar("Network Error: $e", Colors.red);
    } finally {
      _resumeScanner();
    }
  }

  void _resumeScanner() {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        isProcessing = false;
        controller?.start();
      }
    });
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 1. Loading State
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // 2. Setup Profile State
    if (!hasProfile) {
      return Scaffold(
        appBar: AppBar(title: const Text("Setup Profile")),
        body: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.person_add, size: 80, color: Colors.blue),
              const SizedBox(height: 30),
              TextField(
                controller: _idController,
                decoration: const InputDecoration(
                  labelText: "Student ID *",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.badge),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: "Name (Optional)",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _saveProfile,
                  icon: const Icon(Icons.check_circle),
                  label: const Text("Save & Start Scanning", style: TextStyle(fontSize: 16)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                ),
              )
            ],
          ),
        ),
      );
    }

    // 3. Scanner State
    return Scaffold(
      appBar: AppBar(
        title: const Text("Scan to Attend"),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _clearProfile,
            tooltip: "Reset Profile",
          )
        ],
      ),
      body: Stack(
        children: [
          // Scanner View
          MobileScanner(controller: controller!, onDetect: _onDetect),
          
          // Overlay UI
          Align(
            alignment: Alignment.topCenter,
            child: Container(
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(30),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10)],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.verified_user, color: Colors.green),
                  const SizedBox(width: 10),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("ID: $studentId", style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (studentName != null) Text("Name: $studentName"),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          // Loading Overlay
          if (isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}