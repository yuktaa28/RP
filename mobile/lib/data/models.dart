import 'package:uuid/uuid.dart';

class Patient {
  Patient({
    required this.name,
    required this.age,
    required this.sex,
    this.phone,
    required this.diabetesDuration,
    this.hba1c,
    required this.campName,
    String? id,
    DateTime? createdAt,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now();

  final String id;
  final String name;
  final int age;
  final String sex;
  final String? phone;
  final double diabetesDuration;
  final double? hba1c;
  final String campName;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'age': age,
    'sex': sex,
    'phone': phone,
    'diabetes_duration': diabetesDuration,
    'hba1c': hba1c,
    'camp_name': campName,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  factory Patient.fromMap(Map<String, Object?> row) => Patient(
    id: row['id'] as String,
    name: row['name'] as String,
    age: row['age'] as int,
    sex: row['sex'] as String,
    phone: row['phone'] as String?,
    diabetesDuration: (row['diabetes_duration'] as num).toDouble(),
    hba1c: (row['hba1c'] as num?)?.toDouble(),
    campName: row['camp_name'] as String,
    createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
  );
}

class Screening {
  Screening({
    required this.patientId,
    required this.grade,
    required this.confidence,
    required this.qualityScore,
    this.synced = false,
    String? imagePath,
    String? id,
    DateTime? createdAt,
  }) : id = id ?? const Uuid().v4(),
       _imagePath = imagePath,
       createdAt = createdAt ?? DateTime.now();

  final String id;
  final String patientId;
  final int grade;
  final double confidence;
  final double qualityScore;
  final DateTime createdAt;
  final bool synced;
  final String? _imagePath;

  // A logical reference inside the encrypted database, never a gallery path.
  String get imagePath => _imagePath ?? 'sqlcipher://images/$id';

  Map<String, Object?> toMap() => {
    'id': id,
    'patient_id': patientId,
    'image_path': imagePath,
    'grade': grade,
    'confidence': confidence,
    'quality_score': qualityScore,
    'created_at': createdAt.toUtc().toIso8601String(),
    'synced': synced ? 1 : 0,
  };

  factory Screening.fromMap(Map<String, Object?> row) => Screening(
    id: row['id'] as String,
    patientId: row['patient_id'] as String,
    imagePath: row['image_path'] as String,
    grade: row['grade'] as int,
    confidence: (row['confidence'] as num).toDouble(),
    qualityScore: (row['quality_score'] as num).toDouble(),
    createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    synced: row['synced'] == 1,
  );
}

class PatientRecord {
  const PatientRecord({required this.patient, required this.screening});

  final Patient patient;
  final Screening screening;
}
