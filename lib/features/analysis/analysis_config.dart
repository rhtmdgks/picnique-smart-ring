import 'dart:convert';

typedef JsonMap = Map<String, dynamic>;

JsonMap jsonMap(Object? value) => Map<String, dynamic>.from(value as Map);
JsonMap optionalMap(Object? value) =>
    value == null ? <String, dynamic>{} : jsonMap(value);

/// Validated, immutable source configuration. Fail closed with a generic
/// configuration error; never include a report or health measurement in logs.
class AnalysisConfig {
  AnalysisConfig._(
    this.thresholds,
    this.patterns,
    this.messages,
    this.actions,
    this.banned,
  );
  final JsonMap thresholds, patterns, messages, actions, banned;
  static const names = [
    'thresholds',
    'patterns',
    'messages',
    'actions',
    'banned_words',
  ];
  static const directory = 'docs/analysis/config';
  static final token = RegExp(r'\{([^{}]+)\}');
  static const variables = {
    '기준선',
    'Δ',
    '값',
    '시간',
    'day_word',
    '걸음수',
    '목표',
    '남은걸음',
    '효율',
    '차이',
    '분',
    '배수',
    '남은일수',
    '일수',
    '부채',
    '상승',
    '개선항목',
    '추천항목',
    'tst',
    'tst_b',
    'rhr',
    'd_rhr_signed',
    'stress',
    'stress_b',
    'spo2',
    'spo2_b',
    'steps',
    'goal',
    'recovery',
    '시각',
    '증가',
    '점수',
    '약한영역',
    '행동',
    '지표',
    '변화',
    '평균',
    '개선',
    '주의',
  };
  static Object? _freeze(Object? x) {
    if (x is Map)
      return Map<String, dynamic>.unmodifiable(
        x.map<String, dynamic>(
          (key, value) => MapEntry(key as String, _freeze(value)),
        ),
      );
    if (x is List) return List<dynamic>.unmodifiable(x.map(_freeze));
    return x;
  }

  factory AnalysisConfig.parse(Map<String, String> sources) {
    Never invalid() => throw const FormatException('analysis_config_invalid');
    try {
      final documents = names.map((n) {
        final source = sources[n];
        if (source == null) invalid();
        return _freeze(jsonDecode(source)) as JsonMap;
      }).toList();
      final th = documents[0],
          pat = documents[1],
          msg = documents[2],
          act = documents[3],
          ban = documents[4];
      const requiredNumbers = <String, List<String>>{
        'valid': [
          'sleep_detected_h_min',
          'hr_ratio_min',
          'spo2_ratio_min',
          'spo2_worn_h_min',
          'stress_wear_h_min',
          'activity_wear_h_min',
        ],
        'baseline': [
          'window_days',
          'min_valid_days',
          'bedtime_window_days',
          'history_days_needed',
        ],
        'rhr': [
          'slightly_high_min',
          'high_min',
          'low_max',
          'p08_min',
          'p01_min',
        ],
        'spo2': [
          'stable_mean_min',
          'caution_mean_min',
          'danger_mean_lt',
          'p07_mean_lt',
          'p07_delta_le',
        ],
        'stress': [
          'high_mean_min',
          'high_minutes_min',
          'slightly_high_mean_min',
          'delta_min',
          'high_threshold_for_minutes',
        ],
        'steps': [
          'default_goal',
          'goal_factor',
          'goal_min',
          'goal_max',
          'goal_round',
          'goal_personalize_after_days',
          'pct_goal',
          'pct_near',
          'pct_low',
          'surge_factor',
          'sedentary_bouts_min',
        ],
        'sleep': [
          'target_h',
          'index_target_h',
          'tst_enough',
          'tst_slight',
          'tst_short',
          'se_good',
          'se_ok',
          'bed_dev_ok',
          'bed_dev_bad',
          'debt_window_days',
          'debt_l1_h',
          'debt_l2_h',
          'p01_tst_lt',
        ],
        'index': ['min_weight_sum'],
        'patterns': [
          'p07_consecutive_days',
          'p08_consecutive_days',
          'p01_l2_days',
          'p06_days_l1',
          'p06_days_l2',
          'p05_days',
          'p03_window',
          'p03_min_days',
          'p10_gain',
          'multi_pattern_escalate_count',
        ],
        'weekly': ['sleep_h', 'rhr_bpm', 'stress', 'steps_pct', 'index'],
        'push': [
          'l2_cooldown_days',
          'l3_cooldown_hours',
          'max_actions',
          'recent_shown_days',
          'completed_deprioritize_days',
        ],
      };
      for (final entry in requiredNumbers.entries) {
        final section = jsonMap(th[entry.key]);
        for (final key in entry.value) {
          final n = section[key];
          if (n is! num ||
              !n.isFinite ||
              n == 0 ||
              (n < 0 && key != 'p07_delta_le' && key != 'low_max'))
            invalid();
          if ((key.endsWith('_ratio_min') || key == 'min_weight_sum') && n > 1)
            invalid();
          if ((key.endsWith('_days') ||
                  key.endsWith('_window') ||
                  key.endsWith('_count') ||
                  key == 'max_actions') &&
              n != n.round())
            invalid();
        }
      }
      final v = jsonMap(th['valid']);
      if (v['sleep_detected_h_min'] > 24 ||
          v['spo2_worn_h_min'] > 24 ||
          v['stress_wear_h_min'] > 24 ||
          v['activity_wear_h_min'] > 24)
        invalid();
      final s = jsonMap(th['steps']);
      if (s['goal_min'] > s['goal_max'] ||
          s['pct_low'] > s['pct_near'] ||
          s['pct_near'] > s['pct_goal'])
        invalid();
      final p = jsonMap(th['push']);
      if (p['max_actions'] > 3) invalid();
      final o = jsonMap(th['spo2']);
      if (o['danger_mean_lt'] >= o['caution_mean_min'] ||
          o['caution_mean_min'] >= o['stable_mean_min'] ||
          o['stable_mean_min'] > 100)
        invalid();
      final bas = jsonMap(th['baseline']);
      if (bas['min_valid_days'] > bas['window_days'] ||
          bas['bedtime_window_days'] > bas['window_days'])
        invalid();
      final w = jsonMap(th['index']['weights']);
      final weights = ['sleep', 'recovery', 'activity', 'spo2'];
      if (w.length != weights.length ||
          weights.any((k) => w[k] is! num || w[k] <= 0 || w[k] > 1))
        invalid();
      if ((weights.fold<double>(0, (sum, k) => sum + (w[k] as num).toDouble()) -
                  1)
              .abs() >
          0.000001)
        invalid();
      final words = List<String>.from(ban['words'] as List);
      final exemptions = List<String>.from(ban['exempt_footer_ids'] as List);
      if (words.isEmpty || words.any((x) => x.isEmpty)) invalid();
      void safeTemplate(Object? value, {bool exempt = false}) {
        if (value is! String || value.isEmpty) invalid();
        if (!exempt && words.any((w) => value.contains(w))) invalid();
        final remainder = value.replaceAllMapped(token, (m) {
          if (!variables.contains(m.group(1))) invalid();
          return '';
        });
        if (remainder.contains('{') || remainder.contains('}')) invalid();
      }

      final cards = jsonMap(msg['cards']),
          footers = jsonMap(msg['footers']),
          patterns = jsonMap(pat['patterns']);
      const cardIds = [
        'HR-1',
        'HR-2',
        'HR-3',
        'HR-4',
        'OX-1',
        'OX-2',
        'OX-3',
        'ST-1',
        'ST-2',
        'ST-3',
        'AC-1',
        'AC-2',
        'AC-3',
        'AC-4',
        'SL-1',
        'SL-2',
        'SL-3',
        'SL-4',
        'SL-5',
      ];
      for (final id in cardIds) {
        final card = jsonMap(cards[id]);
        safeTemplate(card['text']);
        if (card.containsKey('text_evening'))
          safeTemplate(card['text_evening']);
      }
      for (final id in ['CS-1', 'CS-2', 'CS-3', 'CS-4', 'CS-5'])
        safeTemplate(footers[id], exempt: exemptions.contains(id));
      for (final id in exemptions) {
        if (!footers.containsKey(id)) invalid();
      }
      final priorities = List<String>.from(pat['priority_order'] as List);
      if (priorities.toSet().length != 11 ||
          priorities.length != 11 ||
          List.generate(
            11,
            (i) => 'P${(i + 1).toString().padLeft(2, '0')}',
          ).any((id) => !priorities.contains(id)))
        invalid();
      for (final id in priorities) {
        final def = jsonMap(patterns[id]);
        if (def['problem'] is! bool) invalid();
        for (final k in ['actions', 'l2_actions', 'fallback_actions']) {
          if (k != 'actions' && !def.containsKey(k)) continue;
          for (final aid in List<String>.from(def[k] as List)) {
            if (aid != '__LAST_COMPLETED__' &&
                aid != '__WEAKEST_AREA__' &&
                !act.containsKey(aid))
              invalid();
          }
        }
        for (final group in jsonMap(def['footers']).values) {
          for (final fid in group as List) {
            if (!footers.containsKey(fid)) invalid();
          }
        }
        final evidence = jsonMap(msg['evidence']);
        for (final eid in def['evidence'] as List) {
          if (!evidence.containsKey(eid)) invalid();
        }
        final variants = jsonMap(def['variants']);
        if (variants.isEmpty) invalid();
        for (final variant in variants.values) {
          safeTemplate(variant['headline']);
          safeTemplate(variant['body']);
        }
      }
      for (final a in act.values) {
        safeTemplate(a['title']);
        safeTemplate(a['text']);
        if (a['text_fallback'] != null) safeTemplate(a['text_fallback']);
      }
      for (final id in jsonMap(pat['weakest_area_action']).values) {
        if (!act.containsKey(id)) invalid();
      }
      for (final key in ['BS-1', 'DQ-1', 'DQ-2', 'DQ-3', 'DQ-HEADLINE'])
        safeTemplate(msg['data_quality'][key]);
      for (final e in jsonMap(msg['evidence']).values) {
        safeTemplate(e);
      }
      var previous = 101;
      for (final band in msg['index_bands'] as List) {
        final n = band['min'];
        if (n is! int || n < 0 || n >= previous) invalid();
        previous = n;
        safeTemplate(band['label']);
        safeTemplate(band['text']);
      }
      if (previous != 0) invalid();
      // Exact fixed explanatory disclosure contains banned substring in original package.
      // Not rendered by the unapproved preview; review documented in M0.
      if (msg['index_footnote'] is! String) invalid();
      return AnalysisConfig._(th, pat, msg, act, ban);
    } catch (_) {
      invalid();
    }
  }
}
