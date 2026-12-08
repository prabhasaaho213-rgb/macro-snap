/// Product limits that more than one layer needs to agree on.
///
/// The daily scan allowance is shared across photo and barcode scans. The
/// backend enforces it transactionally; this client copy is only for display.
class AppLimits {
  AppLimits._();

  /// Maximum scans for an active Pro account per IST day.
  static const int proScansPerDay = 10;
}
