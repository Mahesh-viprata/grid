/// Single source of truth for the vacating-notice policy wording.
///
/// The number of days is owned by `properties.notice_period_days`
/// (Settings > Hostel Rules & Policies). Every label that used to say
/// "15-Day" is built from it so a 10-day policy reads "10-Day" everywhere.
///
/// `0` is a valid value and means the hostel has **no fixed notice period**:
/// residents can vacate any time, nothing is flagged as "short notice" and the
/// vacating-notice house rule is switched off (it no longer counts as active).
class VacatingPolicy {
  VacatingPolicy._();

  /// Suggested value when the owner switches the notice period on.
  static const int defaultDays = 15;

  /// Value stored when the hostel has no vacating notice period.
  static const int noNotice = 0;

  static const String ruleKey = 'vacating_notice';

  /// Max number of *active* house rules an owner can enforce at once.
  static const int maxActiveRules = 15;

  /// Quick-pick values offered next to the free-text day field.
  static const List<int> quickPicks = [5, 10, 15, 30];

  /// Falls back to [defaultDays] for null / negative values. `0` is kept
  /// because it means "no notice period".
  static int normalize(int? days) => (days == null || days < 0) ? defaultDays : days;

  /// True when a minimum notice period applies.
  static bool isRequired(int? days) => normalize(days) > 0;

  /// `10` -> `10-Day`, `0` -> `No-Notice`
  static String dayLabel(int days) => isRequired(days) ? '${normalize(days)}-Day' : 'No-Notice';

  /// `10` -> `10 days` (`1` -> `1 day`, `0` -> `no notice period`)
  static String daysText(int days) {
    final d = normalize(days);
    if (d == 0) return 'no notice period';
    return d == 1 ? '1 day' : '$d days';
  }

  /// Title of the "Vacating Pipeline" page / section.
  static String pipelineTitle(int days) =>
      isRequired(days) ? '${dayLabel(days)} Vacating Pipeline' : 'Vacating Pipeline';

  /// Label for the button that starts a vacating notice.
  static String startNoticeLabel(int days, {bool anyway = false}) {
    final base = isRequired(days) ? 'Start ${dayLabel(days)} Notice' : 'Start Notice';
    return anyway ? '$base Anyway' : base;
  }

  /// "Actively Serving 10-Day Notice" / "Actively Serving Notice".
  static String activelyServingTitle(int days) =>
      isRequired(days) ? 'Actively Serving ${dayLabel(days)} Notice' : 'Actively Serving Notice';

  /// One-line description of the policy shown in dialogs.
  static String policyLine(int days) => isRequired(days)
      ? 'House Rules Policy: Minimum ${dayLabel(days)} Notice'
      : 'House Rules Policy: No fixed notice period';

  /// Badge text for a notice that was served for [served] days.
  static String noticeBadge(int days, int served, {bool ownerOverride = false}) {
    if (ownerOverride) return 'Eligible (Owner Override Approved)';
    if (!isRequired(days)) return 'Eligible (No Notice Period Required)';
    if (served >= days) return 'Eligible (Full Notice Served)';
    return 'Short Notice Warning ($served of $days Days)';
  }

  static String ruleTitle(int days) =>
      isRequired(days) ? '${dayLabel(days)} Vacating Notice' : 'Vacating Notice';

  static String ruleDescription(int days) => isRequired(days)
      ? 'You have agreed to serve at least ${daysText(days)} written departure notice '
          'to qualify for full security deposit refund upon checkout.'
      : 'This hostel has no fixed vacating notice period. Residents may vacate on the '
          'departure date agreed with the owner.';

  static bool isPolicyRule(Map<String, dynamic> rule) => rule['rule_key'] == ruleKey;

  static bool isRuleEnabled(Map<String, dynamic> rule) =>
      rule['is_enabled'] == true || rule['is_enabled'] == 1;

  /// How many rules in [rules] are currently active (enabled). Only these
  /// count towards the [maxActiveRules] cap.
  static int activeCount(Iterable<Map<String, dynamic>> rules) => rules.where(isRuleEnabled).length;

  /// Rewrites the title/description of the vacating-notice rule in [rules]
  /// (in place) to match [days]. Returns true when something changed.
  static bool applyToRules(List<Map<String, dynamic>> rules, int days) {
    var changed = false;
    for (final r in rules) {
      if (!isPolicyRule(r)) continue;
      final title = ruleTitle(days);
      final desc = ruleDescription(days);
      if (r['title'] != title || r['description'] != desc) {
        r['title'] = title;
        r['description'] = desc;
        changed = true;
      }
    }
    return changed;
  }
}
