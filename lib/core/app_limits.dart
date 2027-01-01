/// Product limits that more than one layer needs to agree on.
///
/// The daily AI allowance covers photo scans, rechecks and typed estimates. The
/// backend enforces it transactionally; this client copy is only for display.
class AppLimits {
  AppLimits._();

  /// Maximum shared AI scans for an active Pro account per IST day.
  static const int proScansPerDay = 8;
  static const int proGuruChatsPerDay = 3;
  static const int proDietPlansPerMonth = 4;
}
