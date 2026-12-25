class UserProfile {
  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String? jobTitle;
  final String role; // 'admin' or 'user'
  final bool isActive;
  final bool isDeleted;
  final String preferredCurrency;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.jobTitle,
    required this.role,
    required this.isActive,
    this.isDeleted = false,
    this.preferredCurrency = 'INR',
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isAdmin => role == 'admin' && isActive && !isDeleted;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      fullName: (json['full_name'] as String?) ?? 'Unknown',
      email: (json['email'] as String?) ?? '',
      phone: json['phone'] as String?,
      jobTitle: json['job_title'] as String?,
      role: (json['role'] as String?) ?? 'user',
      isActive: (json['is_active'] as bool?) ?? false,
      isDeleted: (json['is_deleted'] as bool?) ?? false,
      preferredCurrency: (json['preferred_currency'] as String?) ?? 'INR',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}
