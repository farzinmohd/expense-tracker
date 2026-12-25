class CompanySettings {
  final int id;
  final String companyName;
  final String companyAddress;
  final String companyPhone;
  final String companyEmail;
  final String taxNumber;
  final String defaultCurrency;
  final DateTime updatedAt;

  const CompanySettings({
    this.id = 1,
    required this.companyName,
    this.companyAddress = '',
    this.companyPhone = '',
    this.companyEmail = '',
    this.taxNumber = '',
    this.defaultCurrency = 'INR',
    required this.updatedAt,
  });

  factory CompanySettings.defaults() => CompanySettings(
        companyName: 'Expensey Company',
        updatedAt: DateTime.now(),
      );

  factory CompanySettings.fromJson(Map<String, dynamic> json) {
    return CompanySettings(
      id: (json['id'] as num?)?.toInt() ?? 1,
      companyName: (json['company_name'] as String?) ?? 'Expensey Company',
      companyAddress: (json['company_address'] as String?) ?? '',
      companyPhone: (json['company_phone'] as String?) ?? '',
      companyEmail: (json['company_email'] as String?) ?? '',
      taxNumber: (json['tax_number'] as String?) ?? '',
      defaultCurrency: (json['default_currency'] as String?) ?? 'INR',
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  CompanySettings copyWith({
    String? companyName,
    String? companyAddress,
    String? companyPhone,
    String? companyEmail,
    String? taxNumber,
    String? defaultCurrency,
  }) {
    return CompanySettings(
      id: id,
      companyName: companyName ?? this.companyName,
      companyAddress: companyAddress ?? this.companyAddress,
      companyPhone: companyPhone ?? this.companyPhone,
      companyEmail: companyEmail ?? this.companyEmail,
      taxNumber: taxNumber ?? this.taxNumber,
      defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      updatedAt: updatedAt,
    );
  }
}
