import 'package:evaluation_app_flutter/l10n/app_localizations.dart';

/// Maps backend / internal status codes to short localized badge text.
extension LocalizedAuditStatus on AppLocalizations {
  String localizedAuditStatus(String status) {
    switch (status.toUpperCase()) {
      case 'EXCELLENT':
        return statusExcellent;
      case 'MOYEN':
      case 'MEDIUM':
        return statusMedium;
      case 'FAIBLE':
      case 'CRITIQUE':
      case 'LOW':
        return statusWeak;
      case 'INCOMPLET':
      case 'INCOMPLETE':
        return statusIncomplete;
      case 'BON':
      case 'GOOD':
        return statusGood;
      default:
        return status;
    }
  }
}
