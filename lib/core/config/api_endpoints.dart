import 'package:flutter_dotenv/flutter_dotenv.dart';

class ApiEndpoints {
  ApiEndpoints._();

  static String get baseUrl {
    final v = dotenv.env['BASE_URL'] ?? '';
    if (v.trim().isNotEmpty) return v.trim();
    return 'http://localhost:9090';
  }

  static String get apiPrefix => (dotenv.env['API_PREFIX'] ?? '/api').trim();

  static String join(String a, String b) {
    final aa = a.endsWith('/') ? a.substring(0, a.length - 1) : a;
    final bb = b.startsWith('/') ? b : '/$b';
    return '$aa$bb';
  }

  // Public / Health
  static String get root => baseUrl;
  static String get health => join(baseUrl, '/health');
  static String get swagger => join(baseUrl, '/api-docs');

  // Auth / Users
  static String get login => join(baseUrl, '/login');
  static String get apiRoot => join(baseUrl, apiPrefix);
  static String get userRole => join(baseUrl, '$apiPrefix/user-role');
  static String get masterRole => join(baseUrl, '$apiPrefix/master-role');
  static String get userDetails => join(baseUrl, '$apiPrefix/user-dtls');

  // Master Data
  static String get masterCollege => join(baseUrl, '/master-college');
  static String get masterDepts => join(baseUrl, '$apiPrefix/master-depts');
  static String get masterAcadYear =>
      join(baseUrl, '$apiPrefix/master-acadyear');
  static String get collegeGroup => join(baseUrl, '$apiPrefix/college-group');
  static String get course => join(baseUrl, '$apiPrefix/course');
  static String get subject => join(baseUrl, '$apiPrefix/subject');
  static String get subjectList => join(baseUrl, '$apiPrefix/subject/list');
  static String get subjectCourse => join(baseUrl, '$apiPrefix/subject-course');
  static String get subjectElective =>
      join(baseUrl, '$apiPrefix/subject-elective');
  static String get classRoom => join(baseUrl, '$apiPrefix/class-room');
  static String get teacher => join(baseUrl, '$apiPrefix/teacher');
  static String get teacherDetails => join(baseUrl, '$apiPrefix/teacher-dtls');
  static String get teacherAvailabilityManager =>
      join(baseUrl, '$apiPrefix/teacher-availability-manager');

  // Students / Bulk
  static String get students => join(baseUrl, '$apiPrefix/students');
  static String get studentsUp => join(baseUrl, '$apiPrefix/students-up');
  static String get bulkStudents => join(baseUrl, '$apiPrefix/bulk-students');
  static String get student => join(baseUrl, '$apiPrefix/student');

  // Teacher Bulk
  static String get teacherMasterBulkUp =>
      join(baseUrl, '$apiPrefix/teacher-master-bulk-up');

  // Routine / Exam / Attendance
  static String get dailyRoutine => join(baseUrl, '$apiPrefix/daily-routine');
  static String get collegeDailyRoutine =>
      join(baseUrl, '$apiPrefix/college-daily-routine');
  static String get examRoutineManager =>
      join(baseUrl, '$apiPrefix/exam-routine-manager');
  static String get collegeAttendanceManager =>
      join(baseUrl, '$apiPrefix/CollegeAttendenceManager');
  static String get employeeAttendance =>
      join(baseUrl, '$apiPrefix/employee-attendance');

  // Course Offering / Registration / Results
  static String get courseOffering =>
      join(baseUrl, '$apiPrefix/course-offering');
  static String get courseRegistration =>
      join(baseUrl, '$apiPrefix/course-registration');
  static String get examResult => join(baseUrl, '$apiPrefix/exam-result');
  static String get examResultRaw =>
      join(baseUrl, '$apiPrefix/exam-result-raw');

  // CMS / Finance
  static String get cmsFeeStructure =>
      join(baseUrl, '$apiPrefix/cms-fee-structure');
  static String get cmsPayments => join(baseUrl, '$apiPrefix/cms-payments');
  static String get cmsStudentFeeInvoice =>
      join(baseUrl, '$apiPrefix/cms-student-fee-invoice');
  static String get cmsStuScholarship =>
      join(baseUrl, '$apiPrefix/cms-stu-scholarship');
  static String get cmsStuAttendanceAdd =>
      join(baseUrl, '$apiPrefix/cms-stu-attendance/add');
  static String get finMasterStudent =>
      join(baseUrl, '$apiPrefix/fin-master-student');

  // Misc / Utilities
  static String get chartData => join(baseUrl, '$apiPrefix/chart-data');
  static String get calendarAttendance =>
      join(baseUrl, '$apiPrefix/calendar-attendance');
  static String get smsDevice => join(baseUrl, '$apiPrefix/sms-device');
  static String get whiteboardCms => join(baseUrl, '$apiPrefix/whiteboard-cms');
  static String get demandLetters => join(baseUrl, '$apiPrefix/demand-letters');
  static String get teacherInfo => join(baseUrl, '$apiPrefix/teacher-info');
  static String get studentInformation =>
      join(baseUrl, '$apiPrefix/student-information');
  static String get leaveApplication =>
      join(baseUrl, '$apiPrefix/leave-application');
  static String get studentAy => join(baseUrl, '$apiPrefix/student-ay');

  // Events / Announcements / Notices
  static String get events => join(baseUrl, '$apiPrefix/events');
  static String get announcements => join(baseUrl, '$apiPrefix/announcements');
  static String get notices => join(baseUrl, '$apiPrefix/notices');

  // Campus Activity
  static String get campusActivity =>
      join(baseUrl, '$apiPrefix/campus-activity');

  // Master Fetcher
  static String get master => join(baseUrl, '$apiPrefix/master');
  static String get masterFetchAll =>
      join(baseUrl, '$apiPrefix/master/fetch-all');

  static get masterEvents => null;
}
