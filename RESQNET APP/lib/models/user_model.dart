class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String phoneNumber;
  final bool phoneVerified;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final DateTime createdAt;

  UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    this.phoneVerified = false,
    required this.emergencyContactName,
    required this.emergencyContactPhone,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'phoneNumber': phoneNumber,
      'phoneVerified': phoneVerified,
      'emergencyContactName': emergencyContactName,
      'emergencyContactPhone': emergencyContactPhone,
      'createdAt': createdAt,
    };
  }
}
