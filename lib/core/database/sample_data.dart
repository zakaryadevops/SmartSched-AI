import '../../features/models/classroom.dart';
import '../../features/models/course.dart';
import '../../features/models/schedule_config.dart';
import '../../features/models/section.dart';
import '../../features/models/teacher.dart';

class SampleUniversityData {
  final List<Teacher> teachers;
  final List<Course> courses;
  final List<StudentSection> sections;
  final List<Classroom> classrooms;
  final List<CourseRequirement> requirements;
  final ScheduleConfig config;

  const SampleUniversityData({
    required this.teachers,
    required this.courses,
    required this.sections,
    required this.classrooms,
    required this.requirements,
    required this.config,
  });

  static SampleUniversityData build() {
    final config = ScheduleConfig.defaults();

    TeacherAvailability unavail(String teacherId, String day, int slot) {
      return TeacherAvailability(
        id: 'ta_${teacherId}_${day}_$slot',
        teacherId: teacherId,
        day: day,
        slotIndex: slot,
        isAvailable: false,
      );
    }

    final teachers = <Teacher>[
      Teacher(
        id: 't_ayesha',
        name: 'Dr. Ayesha Khan',
        department: 'Computer Science',
        email: 'ayesha.khan@smartsched.edu',
        maxDailyHours: 4,
        maxWeeklyHours: 14,
        availability: [
          unavail('t_ayesha', 'Friday', 6),
          unavail('t_ayesha', 'Friday', 7),
          unavail('t_ayesha', 'Monday', 0),
        ],
      ),
      Teacher(
        id: 't_bilal',
        name: 'Prof. Bilal Ahmed',
        department: 'Software Engineering',
        email: 'bilal.ahmed@smartsched.edu',
        maxDailyHours: 4,
        maxWeeklyHours: 16,
        availability: [
          unavail('t_bilal', 'Wednesday', 0),
          unavail('t_bilal', 'Wednesday', 1),
        ],
      ),
      Teacher(
        id: 't_sana',
        name: 'Dr. Sana Tariq',
        department: 'Artificial Intelligence',
        email: 'sana.tariq@smartsched.edu',
        maxDailyHours: 4,
        maxWeeklyHours: 14,
        availability: [
          unavail('t_sana', 'Tuesday', 7),
          unavail('t_sana', 'Thursday', 7),
          unavail('t_sana', 'Friday', 0),
        ],
      ),
      Teacher(
        id: 't_omar',
        name: 'Mr. Omar Farooq',
        department: 'Computer Networks',
        email: 'omar.farooq@smartsched.edu',
        maxDailyHours: 4,
        maxWeeklyHours: 14,
        availability: [
          unavail('t_omar', 'Monday', 7),
          unavail('t_omar', 'Friday', 5),
        ],
      ),
      Teacher(
        id: 't_hina',
        name: 'Ms. Hina Malik',
        department: 'Database Systems',
        email: 'hina.malik@smartsched.edu',
        maxDailyHours: 4,
        maxWeeklyHours: 12,
        availability: [
          unavail('t_hina', 'Thursday', 0),
          unavail('t_hina', 'Thursday', 1),
        ],
      ),
      Teacher(
        id: 't_kamran',
        name: 'Dr. Kamran Siddiqui',
        department: 'Mathematics',
        email: 'kamran.s@smartsched.edu',
        maxDailyHours: 4,
        maxWeeklyHours: 14,
        availability: [
          unavail('t_kamran', 'Tuesday', 0),
          unavail('t_kamran', 'Friday', 7),
        ],
      ),
      Teacher(
        id: 't_nadia',
        name: 'Ms. Nadia Rehman',
        department: 'Mobile & Web Dev',
        email: 'nadia.rehman@smartsched.edu',
        maxDailyHours: 4,
        maxWeeklyHours: 14,
        availability: [
          unavail('t_nadia', 'Monday', 6),
          unavail('t_nadia', 'Wednesday', 7),
        ],
      ),
      Teacher(
        id: 't_usman',
        name: 'Mr. Usman Raza',
        department: 'Computer Architecture',
        email: 'usman.raza@smartsched.edu',
        maxDailyHours: 4,
        maxWeeklyHours: 14,
        availability: [
          unavail('t_usman', 'Tuesday', 6),
          unavail('t_usman', 'Thursday', 6),
        ],
      ),
      Teacher(
        id: 't_fatima',
        name: 'Dr. Fatima Noor',
        department: 'Cybersecurity',
        email: 'fatima.noor@smartsched.edu',
        maxDailyHours: 4,
        maxWeeklyHours: 12,
        availability: [
          unavail('t_fatima', 'Monday', 0),
          unavail('t_fatima', 'Wednesday', 6),
        ],
      ),
    ];

    final sections = <StudentSection>[
      const StudentSection(
        id: 'sec_cs2a',
        code: 'BSCS-2A',
        name: 'CS Semester 2 - Section A',
        program: 'BSCS',
        semester: 2,
        studentCount: 42,
      ),
      const StudentSection(
        id: 'sec_cs4a',
        code: 'BSCS-4A',
        name: 'CS Semester 4 - Section A',
        program: 'BSCS',
        semester: 4,
        studentCount: 38,
      ),
      const StudentSection(
        id: 'sec_cs6a',
        code: 'BSCS-6A',
        name: 'CS Semester 6 - Section A',
        program: 'BSCS',
        semester: 6,
        studentCount: 45,
      ),
      const StudentSection(
        id: 'sec_se4a',
        code: 'BSSE-4A',
        name: 'SE Semester 4 - Section A',
        program: 'BSSE',
        semester: 4,
        studentCount: 34,
      ),
    ];

    final classrooms = <Classroom>[
      const Classroom(
        id: 'rm_101',
        code: 'R-101',
        name: 'Lecture Hall 101',
        building: 'Academic Block A',
        capacity: 50,
        type: ClassroomType.lecture,
      ),
      const Classroom(
        id: 'rm_102',
        code: 'R-102',
        name: 'Lecture Room 102',
        building: 'Academic Block A',
        capacity: 45,
        type: ClassroomType.lecture,
      ),
      const Classroom(
        id: 'rm_201',
        code: 'R-201',
        name: 'Seminar Hall 201',
        building: 'Academic Block B',
        capacity: 60,
        type: ClassroomType.lecture,
      ),
      const Classroom(
        id: 'rm_202',
        code: 'R-202',
        name: 'Tutorial Room 202',
        building: 'Academic Block B',
        capacity: 36,
        type: ClassroomType.lecture,
      ),
      const Classroom(
        id: 'lab_1',
        code: 'LAB-1',
        name: 'Computing Lab 1',
        building: 'IT Center',
        capacity: 50,
        type: ClassroomType.lab,
      ),
      Classroom(
        id: 'lab_2',
        code: 'LAB-2',
        name: 'AI & Systems Lab 2',
        building: 'IT Center',
        capacity: 40,
        type: ClassroomType.lab,
        unavailableSlots: {Classroom.slotKey('Friday', 7)},
      ),
    ];

    final courses = <Course>[
      const Course(
        id: 'c_ds',
        code: 'CS-201',
        name: 'Data Structures & Algorithms',
        defaultTeacherId: 't_ayesha',
        creditHours: 3,
        durationSlots: 1,
        isLab: false,
        colorValue: 0xFF1E40AF,
      ),
      const Course(
        id: 'c_ds_lab',
        code: 'CS-201L',
        name: 'Data Structures Lab',
        defaultTeacherId: 't_ayesha',
        creditHours: 1,
        durationSlots: 2,
        isLab: true,
        colorValue: 0xFF0E7490,
      ),
      const Course(
        id: 'c_db',
        code: 'CS-212',
        name: 'Database Systems',
        defaultTeacherId: 't_hina',
        creditHours: 3,
        durationSlots: 1,
        isLab: false,
        colorValue: 0xFF0F766E,
      ),
      const Course(
        id: 'c_db_lab',
        code: 'CS-212L',
        name: 'Database Systems Lab',
        defaultTeacherId: 't_hina',
        creditHours: 1,
        durationSlots: 2,
        isLab: true,
        colorValue: 0xFF047857,
      ),
      const Course(
        id: 'c_os',
        code: 'CS-301',
        name: 'Operating Systems',
        defaultTeacherId: 't_usman',
        creditHours: 3,
        durationSlots: 1,
        isLab: false,
        colorValue: 0xFF334155,
      ),
      const Course(
        id: 'c_ai',
        code: 'AI-305',
        name: 'Artificial Intelligence',
        defaultTeacherId: 't_sana',
        creditHours: 3,
        durationSlots: 1,
        isLab: false,
        colorValue: 0xFF6D28D9,
      ),
      const Course(
        id: 'c_mad',
        code: 'SE-310',
        name: 'Mobile App Development',
        defaultTeacherId: 't_nadia',
        creditHours: 3,
        durationSlots: 1,
        isLab: false,
        colorValue: 0xFF0369A1,
      ),
      const Course(
        id: 'c_mad_lab',
        code: 'SE-310L',
        name: 'Mobile App Dev Lab',
        defaultTeacherId: 't_nadia',
        creditHours: 1,
        durationSlots: 2,
        isLab: true,
        colorValue: 0xFF4338CA,
      ),
      const Course(
        id: 'c_cn',
        code: 'CS-304',
        name: 'Computer Networks',
        defaultTeacherId: 't_omar',
        creditHours: 3,
        durationSlots: 1,
        isLab: false,
        colorValue: 0xFFB45309,
      ),
      const Course(
        id: 'c_dm',
        code: 'MT-202',
        name: 'Discrete Mathematics',
        defaultTeacherId: 't_kamran',
        creditHours: 3,
        durationSlots: 1,
        isLab: false,
        colorValue: 0xFFBE123C,
      ),
      const Course(
        id: 'c_se',
        code: 'SE-205',
        name: 'Software Engineering',
        defaultTeacherId: 't_bilal',
        creditHours: 3,
        durationSlots: 1,
        isLab: false,
        colorValue: 0xFF1D4ED8,
      ),
      const Course(
        id: 'c_sec',
        code: 'CY-302',
        name: 'Information Security',
        defaultTeacherId: 't_fatima',
        creditHours: 3,
        durationSlots: 1,
        isLab: false,
        colorValue: 0xFF7E22CE,
      ),
    ];

    final requirements = <CourseRequirement>[
      // BSCS-2A (11 lectures, 13 slots)
      const CourseRequirement(
        id: 'req_1',
        courseId: 'c_ds',
        sectionId: 'sec_cs2a',
        teacherId: 't_ayesha',
        weeklyLectures: 3,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_2',
        courseId: 'c_ds_lab',
        sectionId: 'sec_cs2a',
        teacherId: 't_ayesha',
        weeklyLectures: 1,
        durationSlots: 2,
      ),
      const CourseRequirement(
        id: 'req_3',
        courseId: 'c_dm',
        sectionId: 'sec_cs2a',
        teacherId: 't_kamran',
        weeklyLectures: 3,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_4',
        courseId: 'c_db',
        sectionId: 'sec_cs2a',
        teacherId: 't_hina',
        weeklyLectures: 2,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_5',
        courseId: 'c_se',
        sectionId: 'sec_cs2a',
        teacherId: 't_bilal',
        weeklyLectures: 2,
        durationSlots: 1,
      ),

      // BSCS-4A (10 lectures, 11 slots)
      const CourseRequirement(
        id: 'req_6',
        courseId: 'c_db',
        sectionId: 'sec_cs4a',
        teacherId: 't_hina',
        weeklyLectures: 2,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_7',
        courseId: 'c_db_lab',
        sectionId: 'sec_cs4a',
        teacherId: 't_hina',
        weeklyLectures: 1,
        durationSlots: 2,
      ),
      const CourseRequirement(
        id: 'req_8',
        courseId: 'c_os',
        sectionId: 'sec_cs4a',
        teacherId: 't_usman',
        weeklyLectures: 3,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_9',
        courseId: 'c_cn',
        sectionId: 'sec_cs4a',
        teacherId: 't_omar',
        weeklyLectures: 2,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_10',
        courseId: 'c_dm',
        sectionId: 'sec_cs4a',
        teacherId: 't_kamran',
        weeklyLectures: 2,
        durationSlots: 1,
      ),

      // BSCS-6A (11 lectures, 12 slots)
      const CourseRequirement(
        id: 'req_11',
        courseId: 'c_ai',
        sectionId: 'sec_cs6a',
        teacherId: 't_sana',
        weeklyLectures: 3,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_12',
        courseId: 'c_mad',
        sectionId: 'sec_cs6a',
        teacherId: 't_nadia',
        weeklyLectures: 2,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_13',
        courseId: 'c_mad_lab',
        sectionId: 'sec_cs6a',
        teacherId: 't_nadia',
        weeklyLectures: 1,
        durationSlots: 2,
      ),
      const CourseRequirement(
        id: 'req_14',
        courseId: 'c_cn',
        sectionId: 'sec_cs6a',
        teacherId: 't_omar',
        weeklyLectures: 2,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_15',
        courseId: 'c_sec',
        sectionId: 'sec_cs6a',
        teacherId: 't_fatima',
        weeklyLectures: 3,
        durationSlots: 1,
      ),

      // BSSE-4A (10 lectures, 11 slots)
      const CourseRequirement(
        id: 'req_16',
        courseId: 'c_se',
        sectionId: 'sec_se4a',
        teacherId: 't_bilal',
        weeklyLectures: 3,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_17',
        courseId: 'c_os',
        sectionId: 'sec_se4a',
        teacherId: 't_usman',
        weeklyLectures: 2,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_18',
        courseId: 'c_mad',
        sectionId: 'sec_se4a',
        teacherId: 't_nadia',
        weeklyLectures: 2,
        durationSlots: 1,
      ),
      const CourseRequirement(
        id: 'req_19',
        courseId: 'c_ds_lab',
        sectionId: 'sec_se4a',
        teacherId: 't_ayesha',
        weeklyLectures: 1,
        durationSlots: 2,
      ),
      const CourseRequirement(
        id: 'req_20',
        courseId: 'c_sec',
        sectionId: 'sec_se4a',
        teacherId: 't_fatima',
        weeklyLectures: 2,
        durationSlots: 1,
      ),
    ];

    return SampleUniversityData(
      teachers: teachers,
      courses: courses,
      sections: sections,
      classrooms: classrooms,
      requirements: requirements,
      config: config,
    );
  }
}
