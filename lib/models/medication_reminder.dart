class MedicationReminder {
  final String id;
  final String userId;
  final String medicineName;
  final String dosage;
  final String timeOfDay; // Format "HH:mm"
  final String frequency; // e.g. "Setiap Hari", "3x Sehari", "Sesudah Makan"
  final String notes;
  final bool isActive;
  final DateTime createdAt;

  const MedicationReminder({
    required this.id,
    required this.userId,
    required this.medicineName,
    required this.dosage,
    required this.timeOfDay,
    this.frequency = 'Setiap Hari',
    this.notes = '',
    this.isActive = true,
    required this.createdAt,
  });

  factory MedicationReminder.fromMap(Map<String, dynamic> map) {
    return MedicationReminder(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      medicineName: map['medicineName'] ?? '',
      dosage: map['dosage'] ?? '',
      timeOfDay: map['timeOfDay'] ?? '08:00',
      frequency: map['frequency'] ?? 'Setiap Hari',
      notes: map['notes'] ?? '',
      isActive: map['isActive'] != false,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'medicineName': medicineName,
      'dosage': dosage,
      'timeOfDay': timeOfDay,
      'frequency': frequency,
      'notes': notes,
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  MedicationReminder copyWith({
    String? id,
    String? userId,
    String? medicineName,
    String? dosage,
    String? timeOfDay,
    String? frequency,
    String? notes,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return MedicationReminder(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      medicineName: medicineName ?? this.medicineName,
      dosage: dosage ?? this.dosage,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      frequency: frequency ?? this.frequency,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
