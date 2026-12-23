class AppValidators {
  AppValidators._();

  static String? requiredField(String? value, [String label = 'This field']) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Email is required';
    if (!v.contains('@') || !v.contains('.')) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? phone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length != 10) return 'Enter a valid 10-digit phone number';
    return null;
  }

  static String? nonNegativeNumber(String? value, [String label = 'Value']) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 0) return 'Enter valid $label';
    return null;
  }

  static String? positiveNumber(String? value, [String label = 'Value']) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed <= 0) return '$label must be > 0';
    return null;
  }

  static String? percent(String? value) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 0 || parsed > 100) {
      return 'Enter % between 0 and 100';
    }
    return null;
  }

  static String? url(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty || (!v.startsWith('https://') && !v.startsWith('http://'))) {
      return 'Enter a valid https:// Supabase URL';
    }
    return null;
  }
}
