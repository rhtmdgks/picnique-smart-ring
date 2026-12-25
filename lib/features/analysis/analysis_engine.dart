import 'dart:math' as math;

import 'analysis_config.dart';

/// Immutable normalized input. Missing or invalid typed fields are never
/// inferred from a sensor receipt timestamp or a partial measurement.
class AnalysisRecord {
  AnalysisRecord(JsonMap raw) : data = _normalize(raw);
  final JsonMap data;
  static JsonMap _normalize(JsonMap raw) {
    final result = <String, dynamic>{'date': raw['date']};
    const fields = {
      'sleep': ['tst_h', 'se_pct', 'detected_h'],
      'hr': ['rhr_bpm', 'valid_ratio'],
      'spo2': ['mean_pct', 'valid_ratio', 'worn_sleep_h'],
      'stress': ['mean', 'high_min', 'wear_h'],
      'activity': ['steps', 'sedentary_bouts', 'wear_h'],
    };
    for (final e in fields.entries) {
      final object = raw[e.key];
      if (object is! Map) {
        result[e.key] = null;
        continue;
      }
      final section = jsonMap(object);
      bool valid(String k) {
        final x = section[k];
        if (x is! num || !x.isFinite || x < 0) return false;
        if (k == 'valid_ratio') return x <= 1;
        if (['se_pct', 'mean_pct', 'mean'].contains(k)) return x <= 100;
        if (k.endsWith('_h')) return x <= 24;
        if (k == 'high_min') return x <= 1440;
        if (k == 'steps' || k == 'sedentary_bouts') return x == x.round();
        if (k == 'rhr_bpm') return x > 0 && x <= 300;
        return true;
      }

      if (!e.value.every(valid)) {
        result[e.key] = null;
        continue;
      }
      if (e.key == 'sleep') {
        final bedtime = section['bedtime'];
        if (bedtime != null &&
            (bedtime is! String ||
                !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(bedtime))) {
          section.remove('bedtime');
        }
      }
      result[e.key] = Map<String, dynamic>.unmodifiable(section);
    }
    return Map<String, dynamic>.unmodifiable(result);
  }
}

class AnalysisContext {
  AnalysisContext([JsonMap raw = const {}])
    : data = Map<String, dynamic>.unmodifiable(raw);
  final JsonMap data;
}

enum AnalysisMode { morning, evening }

class AnalysisEngine {
  const AnalysisEngine(this.cfg);
  final AnalysisConfig cfg;
  JsonMap get th => cfg.thresholds;
  JsonMap get pat => cfg.patterns;
  JsonMap get msg => cfg.messages;
  JsonMap get act => cfg.actions;
  num _clamp(num x, [num lo = 0, num hi = 100]) =>
      math.max(lo, math.min(hi, x));
  num? _median(List<num> values) {
    if (values.isEmpty) return null;
    final sorted = [...values]..sort();
    final n = sorted.length;
    return n.isOdd ? sorted[n ~/ 2] : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
  }

  int _rnd(num x) => x >= 0 ? (x + 0.5).floor() : -(-x + 0.5).floor();
  // Python reference uses half-even for explicitly round()ed values.
  int _evenRound(num x) {
    final low = x.floor();
    final f = x - low;
    return f == 0.5 ? (low.isEven ? low : low + 1) : x.round();
  }

  String _f1(num x) => x.toStringAsFixed(1);
  String _fint(num x) {
    final s = _rnd(x).toString();
    return s.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  }

  int _bedRel(String s) {
    final parts = s.split(':').map(int.parse).toList();
    return (parts.first * 60 + parts.last - 18 * 60) % 1440;
  }

  String _hhmm(num r) {
    final t = _evenRound(r + 18 * 60) % 1440;
    return '${(t ~/ 60).toString().padLeft(2, '0')}:${(t % 60).toString().padLeft(2, '0')}';
  }

  List<T> _last<T>(List<T> xs, int count) =>
      xs.sublist(math.max(0, xs.length - count));
  num? _mean(List<num> xs) =>
      xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;
  Map<String, bool> _valid(JsonMap r) {
    final v = th['valid'];
    final s = optionalMap(r['sleep']),
        h = optionalMap(r['hr']),
        o = optionalMap(r['spo2']),
        t = optionalMap(r['stress']),
        a = optionalMap(r['activity']);
    return {
      'sleep':
          (s['detected_h'] ?? 0) >= v['sleep_detected_h_min'] &&
          s['tst_h'] != null,
      'hr':
          (h['valid_ratio'] ?? 0) >= v['hr_ratio_min'] && h['rhr_bpm'] != null,
      'spo2':
          (o['valid_ratio'] ?? 0) >= v['spo2_ratio_min'] &&
          (o['worn_sleep_h'] ?? 0) >= v['spo2_worn_h_min'] &&
          o['mean_pct'] != null,
      'stress':
          (t['wear_h'] ?? 0) >= v['stress_wear_h_min'] && t['mean'] != null,
      'act':
          (a['wear_h'] ?? 0) >= v['activity_wear_h_min'] && a['steps'] != null,
    };
  }

  JsonMap _derive(JsonMap rec, List<JsonMap> prior) {
    final b = th['baseline'], s = th['steps'], w = th['sleep'];
    final win = _last(prior, b['window_days'] as int);
    final vf = win.map(_valid).toList();
    (num?, int) base(String flag, String section, String field) {
      final vals = <num>[
        for (var i = 0; i < win.length; i++)
          if (vf[i][flag]!) win[i][section][field] as num,
      ];
      return (
        vals.length >= b['min_valid_days'] ? _median(vals) : null,
        vals.length,
      );
    }

    final f = _valid(rec), d = <String, dynamic>{'date': rec['date'], 'v': f};
    dynamic getField(String section, String field) =>
        optionalMap(rec[section])[field];
    d['rhr'] = f['hr']! ? getField('hr', 'rhr_bpm') : null;
    final hr = base('hr', 'hr', 'rhr_bpm');
    d['b_rhr'] = hr.$1;
    d['n_rhr'] = hr.$2;
    d['spo2'] = f['spo2']! ? getField('spo2', 'mean_pct') : null;
    d['b_spo2'] = base('spo2', 'spo2', 'mean_pct').$1;
    d['stress'] = f['stress']! ? getField('stress', 'mean') : null;
    d['stress_high_h'] = f['stress']!
        ? (getField('stress', 'high_min') ?? 0) / 60
        : null;
    d['b_stress'] = base('stress', 'stress', 'mean').$1;
    for (final k in ['rhr', 'spo2', 'stress']) {
      d['d_$k'] = d[k] != null && d['b_$k'] != null ? d[k] - d['b_$k'] : null;
    }
    d['steps'] = f['act']! ? getField('activity', 'steps') : null;
    d['sedentary'] = f['act']!
        ? getField('activity', 'sedentary_bouts') ?? 0
        : 0;
    final bs = base('act', 'activity', 'steps');
    d['b_steps'] = bs.$1;
    d['goal'] = bs.$1 != null && bs.$2 >= s['goal_personalize_after_days']
        ? _evenRound(
                _clamp(
                      bs.$1! * s['goal_factor'],
                      s['goal_min'],
                      s['goal_max'],
                    ) /
                    s['goal_round'],
              ) *
              s['goal_round']
        : s['default_goal'];
    d['pct'] = d['steps'] == null ? null : d['steps'] / d['goal'] * 100;
    d['surge'] =
        d['steps'] != null &&
        d['b_steps'] != null &&
        d['steps'] >= s['surge_factor'] * d['b_steps'];
    d['tst'] = f['sleep']! ? getField('sleep', 'tst_h') : null;
    d['se'] = f['sleep']! ? getField('sleep', 'se_pct') : null;
    d['tst_b'] = base('sleep', 'sleep', 'tst_h').$1;
    final beds = <num>[
      for (
        var i = math.max(0, win.length - (b['bedtime_window_days'] as int));
        i < win.length;
        i++
      )
        if (vf[i]['sleep']! && win[i]['sleep']['bedtime'] != null)
          _bedRel(win[i]['sleep']['bedtime']),
    ];
    d['bed_median'] = beds.length >= b['min_valid_days'] ? _median(beds) : null;
    d['bed_dev'] =
        f['sleep']! &&
            getField('sleep', 'bedtime') != null &&
            d['bed_median'] != null
        ? (_bedRel(getField('sleep', 'bedtime')) - d['bed_median']).abs()
        : null;
    d['learning'] = d['b_rhr'] == null;
    d['learning_days_left'] = math.max(0, b['min_valid_days'] - hr.$2);
    final sub = <String, dynamic>{
      'sleep': null,
      'recovery': null,
      'activity': null,
      'spo2': null,
    };
    // Fixed coefficients of reference engine's score formula: original
    // thresholds.json does not expose these constants as tunable fields.
    if (d['tst'] != null && d['se'] != null) {
      final tp = _clamp(d['tst'] / w['index_target_h'] * 100),
          sp = _clamp((d['se'] - 60) / 30 * 100);
      if (d['bed_dev'] != null) {
        final rp = _clamp(100 - (d['bed_dev'] - 15) * 4 / 3);
        sub['sleep'] = 0.5 * tp + 0.25 * sp + 0.25 * rp;
      } else {
        sub['sleep'] = (0.5 * tp + 0.25 * sp) / 0.75;
      }
    }
    final parts = <(num, num)>[];
    if (d['d_rhr'] != null)
      parts.add((0.6, _clamp(100 - math.max(0, d['d_rhr']) * 10)));
    if (d['d_stress'] != null)
      parts.add((0.4, _clamp(100 - math.max(0, d['d_stress']) * 3)));
    if (parts.isNotEmpty)
      sub['recovery'] =
          parts.fold<num>(0, (a, x) => a + x.$1 * x.$2) /
          parts.fold<num>(0, (a, x) => a + x.$1);
    if (d['pct'] != null) {
      var a = _clamp(d['pct']);
      if (d['surge'] &&
          sub['recovery'] != null &&
          sub['recovery'] < th['index']['bands'][1])
        a = math.min(a, th['index']['bands'][0]);
      sub['activity'] = a;
    }
    if (d['spo2'] != null) {
      final m = d['spo2'],
          ox = th['spo2'],
          stable = ox['stable_mean_min'],
          caution = ox['caution_mean_min'],
          danger = ox['danger_mean_lt'];
      sub['spo2'] = m >= stable
          ? 100
          : m >= caution
          ? 60 + (m - caution) / (stable - caution) * 40
          : m >= danger
          ? 20 + (m - danger) / (caution - danger) * 40
          : 0;
    }
    d['sub'] = sub;
    final iw = th['index']['weights'];
    final av = sub.entries.where((e) => e.value != null);
    final wsum = av.fold<num>(0, (a, e) => a + iw[e.key]);
    d['index'] = sub['sleep'] != null && wsum >= th['index']['min_weight_sum']
        ? _rnd(av.fold<num>(0, (a, e) => a + iw[e.key] * e.value) / wsum)
        : null;
    final r = th['rhr'], o = th['spo2'], t = th['stress'];
    final dr = d['d_rhr'], ox = d['spo2'], st = d['stress'];
    d['hr_state'] = dr == null
        ? null
        : dr >= r['high_min']
        ? 'HR-3'
        : dr >= r['slightly_high_min']
        ? 'HR-2'
        : dr <= r['low_max']
        ? 'HR-4'
        : 'HR-1';
    d['spo2_state'] = ox == null
        ? null
        : ox < o['caution_mean_min']
        ? 'OX-3'
        : (ox < o['stable_mean_min'] ||
              (d['d_spo2'] != null && d['d_spo2'] <= o['p07_delta_le']))
        ? 'OX-2'
        : 'OX-1';
    d['stress_state'] = st == null
        ? null
        : (st >= t['high_mean_min'] ||
              d['stress_high_h'] * 60 >= t['high_minutes_min'])
        ? 'ST-3'
        : ((d['d_stress'] != null && d['d_stress'] >= t['delta_min']) ||
              st >= t['slightly_high_mean_min'])
        ? 'ST-2'
        : 'ST-1';
    d['act_state'] = d['steps'] == null
        ? null
        : d['surge']
        ? 'AC-4'
        : d['pct'] >= s['pct_goal']
        ? 'AC-1'
        : d['pct'] >= s['pct_near']
        ? 'AC-2'
        : 'AC-3';
    d['sleep_state'] = d['tst'] == null
        ? null
        : d['tst'] >= w['tst_enough']
        ? 'SL-1'
        : d['tst'] >= w['tst_slight']
        ? 'SL-2'
        : 'SL-3';
    d['fl'] = <String, bool>{
      'P01':
          d['tst'] != null &&
          d['tst'] < w['p01_tst_lt'] &&
          ((dr != null && dr >= r['p01_min']) ||
              (d['d_stress'] != null && d['d_stress'] >= t['delta_min'])),
      'P07':
          ox != null &&
          (ox < o['p07_mean_lt'] ||
              (d['d_spo2'] != null && d['d_spo2'] <= o['p07_delta_le'])),
      'P07_90': ox != null && ox < o['danger_mean_lt'],
      'P08': dr != null && dr >= r['p08_min'],
      'P06': d['stress_state'] == 'ST-3',
      'P05': d['pct'] != null && d['pct'] < s['pct_low'],
      'P03': d['bed_dev'] != null && d['bed_dev'] > w['bed_dev_bad'],
      'P04':
          d['surge'] &&
          sub['recovery'] != null &&
          sub['recovery'] < th['index']['bands'][1],
    };
    return d;
  }

  int _consec(List<JsonMap> ds, String key) {
    var n = 0;
    for (final d in ds.reversed) {
      if (d['fl'][key] == true) {
        n++;
      } else {
        break;
      }
    }
    return n;
  }

  JsonMap analyze(
    AnalysisRecord record,
    List<AnalysisRecord> history, {
    AnalysisContext? context,
    AnalysisMode mode = AnalysisMode.morning,
  }) {
    final rec = record.data, ctx = context?.data ?? const <String, dynamic>{};
    try {
      final report = _analyze(
        rec,
        history.map((r) => r.data).toList(),
        ctx,
        mode.name,
      );
      return (report['banned_hits'] as List).isEmpty
          ? report
          : _fallback(rec, mode.name, (report['banned_hits'] as List).length);
    } catch (_) {
      return _fallback(rec, mode.name, 1);
    }
  }

  JsonMap _analyze(
    JsonMap rec,
    List<JsonMap> history,
    JsonMap ctx,
    String mode,
  ) {
    final recs = [...history, rec], n = recs.length;
    final ds = [
      for (var i = math.max(0, n - 14); i < n; i++)
        _derive(recs[i], recs.sublist(0, i)),
    ];
    final t = ds.last, p = th['patterns'], s = th['sleep'];
    final active = <String, JsonMap>{};
    void activate(
      String id,
      int level,
      int days, [
      JsonMap extras = const {},
    ]) => active[id] = {'level': level, 'days': days, ...extras};
    var c = _consec(ds, 'P07');
    if (c >= p['p07_consecutive_days']) {
      final c90 = _consec(ds, 'P07_90');
      final high = c90 >= p['p07_consecutive_days'];
      activate('P07', high ? 3 : 2, high ? c90 : c);
    }
    c = _consec(ds, 'P08');
    if (c >= p['p08_consecutive_days']) activate('P08', 2, c);
    c = _consec(ds, 'P01');
    if (c >= 1) activate('P01', c >= p['p01_l2_days'] ? 2 : 1, c);
    if (t['fl']['P04']) activate('P04', 1, 1);
    final debt = _last(ds, s['debt_window_days'])
        .where((d) => d['tst'] != null)
        .fold<num>(0, (sum, d) => sum + math.max(0, s['target_h'] - d['tst']));
    if (debt >= s['debt_l1_h'])
      activate('P02', debt >= s['debt_l2_h'] ? 2 : 1, 1, {'debt': debt});
    c = _consec(ds, 'P06');
    if (c >= p['p06_days_l1'])
      activate('P06', c >= p['p06_days_l2'] ? 2 : 1, c);
    final devs = _last(ds, p['p03_window'])
        .where((d) => d['bed_dev'] != null)
        .map((d) => d['bed_dev'] as num)
        .toList();
    if (devs.where((d) => d > s['bed_dev_bad']).length >= p['p03_min_days'])
      activate('P03', 1, 1, {'mad': _rnd(_mean(devs)!)});
    if (_consec(ds, 'P05') >= p['p05_days'] ||
        (t['v']['act'] && t['sedentary'] >= th['steps']['sedentary_bouts_min']))
      activate('P05', 1, 1);
    bool problem(String id) => pat['patterns'][id]['problem'] == true;
    if (!active.keys.any(problem) &&
        !t['fl']['P07'] &&
        t['index'] != null &&
        t['index'] >= th['index']['bands'][0] &&
        t['d_rhr'] != null &&
        t['d_rhr'] <= th['rhr']['slightly_high_min'] - 1 &&
        t['stress_state'] == 'ST-1' &&
        t['tst'] != null &&
        t['tst'] >= s['tst_enough'])
      activate('P09', 0, 1);
    final idxs = ds.map((d) => d['index']).toList();
    if (idxs.length >= 14 && idxs.every((x) => x != null)) {
      final nums = idxs.cast<num>(),
          gain = _mean(nums.sublist(7))! - _mean(nums.sublist(0, 7))!;
      if (gain >= p['p10_gain']) activate('P10', 0, 1, {'gain': _rnd(gain)});
    }
    final problems = active.keys.where(problem).toList();
    if (active.isEmpty && t['index'] != null) activate('P11', 0, 1);
    final order = (pat['priority_order'] as List)
        .cast<String>()
        .where(active.containsKey)
        .toList();
    final main = order.firstOrNull,
        secondary = order.length > 1 ? order[1] : null;
    var level = active.values.fold<int>(
      0,
      (a, v) => math.max(a, v['level'] as int),
    );
    if (level == 1 && problems.length >= p['multi_pattern_escalate_count'])
      level = 2;
    return _build(rec, ctx, mode, ds, t, active, main, secondary, level);
  }

  String _format(String template, JsonMap v) => template.replaceAllMapped(
    AnalysisConfig.token,
    (m) => v.containsKey(m.group(1)) ? '${v[m.group(1)]}' : m[0]!,
  );
  JsonMap _build(
    JsonMap rec,
    JsonMap ctx,
    String mode,
    List<JsonMap> ds,
    JsonMap t,
    Map<String, JsonMap> active,
    String? main,
    String? secondary,
    int level,
  ) {
    final s = th['sleep'], limited = t['index'] == null && main == null;
    final sub = jsonMap(t['sub']);
    String? weakest;
    for (final k in ['sleep', 'recovery', 'activity']) {
      if (sub[k] != null && (weakest == null || sub[k] < sub[weakest]))
        weakest = k;
    }
    String intText(dynamic n) => n == null ? '' : _fint(n);
    String decimal(dynamic n) => n == null ? '' : _f1(n);
    final v = <String, dynamic>{
      '기준선': intText(t['b_rhr']),
      'Δ': intText(t['d_rhr']?.abs()),
      '값': '',
      '시간': '',
      'day_word': mode == 'morning' ? '어제' : '오늘',
      '걸음수': intText(t['steps']),
      '목표': _fint(t['goal']),
      '남은걸음': _fint(math.max(0, t['goal'] - (t['steps'] ?? 0))),
    };
    String fmt(String template, [JsonMap vars = const {}]) =>
        _format(template, {...v, ...vars});
    var cards = <JsonMap>[];
    void add(String id, [JsonMap vars = const {}]) {
      final card = msg['cards'][id];
      final txt = mode == 'evening' && card['text_evening'] != null
          ? card['text_evening']
          : card['text'];
      cards.add({'id': id, 'metric': card['metric'], 'text': fmt(txt, vars)});
    }

    if (t['tst'] != null) {
      final diff = (t['tst_b'] ?? s['target_h']) - t['tst'];
      add(t['sleep_state'], {
        '시간': _f1(t['tst']),
        '효율': _fint(t['se']),
        '차이': _f1(math.max(0, diff)),
      });
      if (active.containsKey('P03'))
        add('SL-4', {'분': '${active['P03']!['mad']}'});
      if (active.containsKey('P02'))
        add('SL-5', {'시간': _f1(active['P02']!['debt'])});
    }
    if (t['hr_state'] != null) add(t['hr_state']);
    if (t['spo2_state'] != null) add(t['spo2_state'], {'값': _f1(t['spo2'])});
    if (t['stress_state'] != null)
      add(t['stress_state'], {
        '값': _fint(t['stress']),
        '시간': _f1(t['stress_high_h']),
        '기준선': intText(t['b_stress']),
      });
    if (t['act_state'] != null)
      add(t['act_state'], {
        '배수': (t['b_steps'] ?? 0) != 0 ? _f1(t['steps'] / t['b_steps']) : '',
        '남은걸음': _fint(math.max(0, t['goal'] - t['steps'])),
      });
    final covers = main == null
        ? const []
        : (pat['patterns'][main]['covers'] ?? const []);
    cards = cards.where((c) => !covers.contains(c['metric'])).toList();
    final notes = <JsonMap>[];
    void note(String id, [JsonMap vars = const {}]) =>
        notes.add({'id': id, 'text': _format(msg['data_quality'][id], vars)});
    if (t['learning']) note('BS-1', {'남은일수': t['learning_days_left']});
    if (t['tst'] == null && !limited) note('DQ-1');
    if (t['spo2'] == null && rec['spo2'] != null) note('DQ-2');
    if (rec['activity'] != null && !t['v']['act']) note('DQ-3');
    String? headline, body, evidence;
    List<String> footers = [], actionIds = [];
    JsonMap variant(String key) {
      final variants = jsonMap(pat['patterns'][key]['variants']);
      return jsonMap(
        variants['${active[key]!['level']}'] ??
            variants['default'] ??
            variants.values.first,
      );
    }

    final nameMap = jsonMap(pat['area_names']);
    final weakName = nameMap[weakest] ?? nameMap['sleep'];
    if (main != null) {
      final def = pat['patterns'][main],
          plevel = active[main]!['level'],
          vr = variant(main),
          pv = active[main]!;
      var improved = '전반적인 컨디션'; // Reference label; not a generated sentence.
      if (main == 'P10') {
        num? avg(String k, int a, int b) => _mean(
          ds
              .sublist(a, b)
              .where((d) => d[k] != null)
              .map((d) => d[k] as num)
              .toList(),
        );
        for (final item in [
          ('tst', '수면 시간', th['weekly']['sleep_h'], 1),
          ('rhr', '안정 시 심박수', th['weekly']['rhr_bpm'], -1),
          ('stress', '스트레스', th['weekly']['stress'], -1),
          ('steps', '걸음수', null, 1),
        ]) {
          final a = avg(item.$1, 0, 7), b = avg(item.$1, 7, 14);
          if (a == null || b == null) continue;
          final diff = item.$3 != null
              ? (b - a) * item.$4
              : (a != 0 ? (b - a) / a * 100 : 0);
          if (diff >= (item.$3 ?? th['weekly']['steps_pct'])) {
            improved = item.$2;
            break;
          }
        }
      }
      final bv = <String, dynamic>{
        '일수': pv['days'] ?? 1,
        '값': t['spo2'] != null && main == 'P07'
            ? decimal(t['spo2'])
            : intText(sub['recovery']),
        '기준선': decimal(t['b_spo2']),
        'Δ': intText(t['d_rhr']?.abs()),
        '부채': _f1(pv['debt'] ?? 0),
        '분': pv['mad'] ?? '',
        '배수': (t['steps'] ?? 0) != 0 && (t['b_steps'] ?? 0) != 0
            ? _f1(t['steps'] / t['b_steps'])
            : '',
        '상승': pv['gain'] ?? '',
        '개선항목': improved,
        '추천항목': weakName,
      };
      headline = fmt(vr['headline'], bv);
      body = fmt(vr['body'], bv);
      final ev = <String, dynamic>{
        'tst': decimal(t['tst']),
        'tst_b': decimal(t['tst_b']),
        'rhr': intText(t['rhr']),
        'd_rhr_signed': t['d_rhr'] == null
            ? ''
            : '${t['d_rhr'] >= 0 ? '+' : '-'}${_fint(t['d_rhr'].abs())}',
        'stress': intText(t['stress']),
        'stress_b': intText(t['b_stress']),
        'spo2': decimal(t['spo2']),
        'spo2_b': decimal(t['b_spo2']),
        'steps': intText(t['steps']),
        'goal': _fint(t['goal']),
        'recovery': intText(sub['recovery']),
      };
      const evidenceKeys = {
        'sleep': 'tst',
        'rhr': 'rhr',
        'stress': 'stress',
        'spo2': 'spo2',
        'steps': 'steps',
        'recovery': 'recovery',
      };
      evidence = [
        for (final k in def['evidence'] as List)
          if ((ev[evidenceKeys[k]] ?? '') != '')
            _format(msg['evidence'][k], ev),
      ].join(' · ');
      footers = List<String>.from(def['footers']['$plevel'] ?? const []);
      var ids = List<String>.from(
        plevel == 2 && def['l2_actions'] != null
            ? def['l2_actions']
            : def['actions'],
      );
      if (ids.length == 1 && ids.first == '__LAST_COMPLETED__') {
        final valid = (ctx['recent_completed'] as List? ?? const [])
            .whereType<String>()
            .where(act.containsKey)
            .toList();
        ids = List<String>.from(
          valid.isNotEmpty ? valid.take(2).toList() : def['fallback_actions'],
        );
      }
      if (ids.length == 1 && ids.first == '__WEAKEST_AREA__')
        ids = [
          pat['weakest_area_action'][weakest] ??
              pat['weakest_area_action']['sleep'],
        ];
      final pu = th['push'],
          shown = optionalMap(ctx['shown']),
          done = optionalMap(ctx['completed']);
      if (main != 'P07') {
        final fresh = ids
            .where(
              (i) =>
                  (shown[i] ?? 99) > pu['recent_shown_days'] &&
                  (done[i] ?? 99) > pu['completed_deprioritize_days'],
            )
            .toList();
        ids = [...fresh, ...ids.where((i) => !fresh.contains(i))];
      }
      actionIds = ids.take(pu['max_actions']).toList();
    } else if (limited) {
      headline = msg['data_quality']['DQ-HEADLINE'];
      body = msg['data_quality']['DQ-1'];
    }
    final ba = <String, dynamic>{};
    if (t['bed_median'] != null) ba['시각'] = _hhmm(t['bed_median'] - 30);
    ba.addAll({
      '남은걸음': _fint(t['goal'] - (mode == 'evening' ? (t['steps'] ?? 0) : 0)),
      '목표': _fint(t['goal']),
      '증가':
          '${(t['steps'] ?? 0) < t['goal'] ? _clamp(_evenRound(math.max(0, t['goal'] - (t['steps'] ?? 0)) * 0.3 / 100) * 100, 300, 1000).toInt() : 500}',
    });
    final actions = <JsonMap>[];
    for (final id in actionIds) {
      final a = act[id];
      var txt = a['text'] as String;
      if (txt.contains('{시각}') && !ba.containsKey('시각'))
        txt = a['text_fallback'];
      actions.add({'id': id, 'title': a['title'], 'text': _format(txt, ba)});
    }
    footers.add('CS-1');
    JsonMap? index;
    if (t['index'] != null) {
      final band = (msg['index_bands'] as List).firstWhere(
        (b) => t['index'] >= b['min'],
      );
      index = {
        'score': t['index'],
        'label': band['label'],
        'text': _format(band['text'], {'점수': t['index'], '약한영역': weakName}),
        'sub': sub.map((k, v) => MapEntry(k, v == null ? null : _rnd(v))),
      };
    }
    JsonMap push = {'send': false, 'reason': null};
    if (level == 3) {
      final h = ctx['last_push_l3_hours_ago'];
      push = {
        'send': h == null || h >= th['push']['l3_cooldown_hours'],
        'reason': 'L3',
      };
    } else if (level == 2 && main != null) {
      final since = optionalMap(ctx['last_push_days_ago'])[main];
      push = {
        'send': since == null || since >= th['push']['l2_cooldown_days'],
        'reason': 'L2:$main',
      };
    }
    final report = <String, dynamic>{
      'date': rec['date'],
      'mode': mode,
      'level': level,
      'data_limited': limited,
      'main_pattern': main,
      'sub_pattern': secondary,
      'active_patterns': active.map((k, v) => MapEntry(k, v['level'])),
      'index': index,
      'headline': headline,
      'evidence': evidence,
      'body': body,
      'cards': cards,
      'notes': notes,
      'actions': actions,
      'footers': [
        for (final id in footers) {'id': id, 'text': msg['footers'][id]},
      ],
      'push': push,
    };
    if (secondary != null && main != null) {
      report['sub_headline'] = fmt(variant(secondary)['headline']);
    }
    report['banned_hits'] = _banned(report);
    return report;
  }

  List<String> _banned(JsonMap report) {
    final texts = <String>[
      for (final k in ['headline', 'evidence', 'body', 'sub_headline'])
        if (report[k] is String) report[k],
      for (final k in ['cards', 'notes', 'actions'])
        for (final a in report[k] as List) ...[
          if (a['title'] is String) a['title'],
          a['text'],
        ],
      if (report['index'] != null) ...[
        report['index']['text'],
        report['index']['label'],
      ],
      for (final f in report['footers'] as List)
        if (!(cfg.banned['exempt_footer_ids'] as List).contains(f['id']))
          f['text'],
    ];
    final hits = <String>[];
    for (final x in texts) {
      for (final w in (cfg.banned['words'] as List).cast<String>()) {
        if (x.contains(w)) hits.add(w);
      }
      if (x.contains('{') || x.contains('}')) hits.add('UNRESOLVED');
    }
    return hits;
  }

  JsonMap _fallback(JsonMap rec, String mode, int count) => {
    'date': rec['date'],
    'mode': mode,
    'level': 0,
    'data_limited': true,
    'main_pattern': null,
    'sub_pattern': null,
    'active_patterns': <String, int>{},
    'index': null,
    'headline': msg['data_quality']['DQ-HEADLINE'],
    'body': msg['data_quality']['DQ-1'],
    'evidence': null,
    'cards': <JsonMap>[],
    'notes': <JsonMap>[],
    'actions': <JsonMap>[],
    'footers': [
      {'id': 'CS-1', 'text': msg['footers']['CS-1']},
    ],
    'push': {'send': false, 'reason': null},
    'banned_hits': <String>[],
    'suppressed_count': count,
  };
  static String render(JsonMap r) {
    final index = r['index'];
    final l = <String>[
      if (index != null) '[컨디션 지수 ${index['score']} · ${index['label']}]',
      r['headline'] ?? '',
      if ((r['evidence'] ?? '') != '') '근거: ${r['evidence']}',
      r['body'] ?? '',
      for (final c in r['cards'] as List) '• ${c['text']}',
      for (final n in r['notes'] as List) '※ ${n['text']}',
      for (final a in r['actions'] as List) '▶ ${a['text']}',
      for (final f in r['footers'] as List) f['text'],
    ];
    return l.join('\n');
  }
}
