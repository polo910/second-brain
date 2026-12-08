import 'package:flutter_test/flutter_test.dart';
import 'package:second_brain/tiles/block_data.dart';
import 'package:second_brain/tiles/forecast.dart';

/// Block values compare by value: the dashboard rebuilds a tile only when
/// its data really changed (8.8), so equal data must be equal and hash
/// alike, and any changed field must make it unequal.
void expectValueEquality(Object a, Object same, List<Object> different) {
  expect(a, same);
  expect(a.hashCode, same.hashCode);
  for (final d in different) {
    expect(a == d, isFalse, reason: '$d differs');
  }
}

void main() {
  final d1 = DateTime.utc(2026, 12, 1);
  final d2 = DateTime.utc(2026, 12, 8);

  test('ProgressData: value equality and a safe fraction', () {
    expectValueEquality(
      const ProgressData(done: 2, total: 5),
      const ProgressData(done: 2, total: 5),
      [
        const ProgressData(done: 3, total: 5),
        const ProgressData(done: 2, total: 4),
      ],
    );
    expect(const ProgressData(done: 0, total: 0).fraction, 0);
    expect(const ProgressData(done: 7, total: 5).fraction, 1);
    expect(const ProgressData(done: 1, total: 3).percent, 33);
  });

  test('ListEntry and EntriesData: every field counts; copyWith', () {
    const e = ListEntry(
      id: 'i1',
      label: 'Trening',
      source: EntrySource.routine,
      weekCount: 1,
      weekGoal: 3,
    );
    expectValueEquality(
      e,
      const ListEntry(
        id: 'i1',
        label: 'Trening',
        source: EntrySource.routine,
        weekCount: 1,
        weekGoal: 3,
      ),
      [
        e.copyWith(done: true),
        const ListEntry(
          id: 'i2',
          label: 'Trening',
          source: EntrySource.routine,
          weekCount: 1,
          weekGoal: 3,
        ),
        const ListEntry(
          id: 'i1',
          label: 'Bieg',
          source: EntrySource.routine,
          weekCount: 1,
          weekGoal: 3,
        ),
        const ListEntry(id: 'i1', label: 'Trening', weekCount: 1, weekGoal: 3),
        const ListEntry(
          id: 'i1',
          label: 'Trening',
          source: EntrySource.routine,
          weekCount: 2,
          weekGoal: 3,
        ),
        const ListEntry(
          id: 'i1',
          label: 'Trening',
          source: EntrySource.routine,
          weekCount: 1,
          weekGoal: 4,
        ),
        const ListEntry(
          id: 'i1',
          label: 'Trening',
          source: EntrySource.routine,
          weekCount: 1,
          weekGoal: 3,
          runningOut: true,
        ),
      ],
    );
    final done = e.copyWith(done: true);
    expect(
      [done.id, done.label, done.done, done.weekGoal],
      ['i1', 'Trening', true, 3],
    );
    expect(e.copyWith(), e);

    // Separate (non-const) instances, so equality is by value, not identity.
    // ignore: prefer_const_constructors
    expectValueEquality(EntriesData([e]), EntriesData([e]), [
      EntriesData([done]),
      const EntriesData([]),
      // ignore: prefer_const_constructors
      EntriesData([e, e]),
    ]);
  });

  test('CountdownData: whole calendar days, value equality', () {
    final c = CountdownData(
      title: 'Urodziny mamy',
      date: DateTime(2027, 3, 12),
    );
    expect(c.daysFrom(DateTime(2027, 3, 12, 23, 59)), 0);
    expect(c.daysFrom(DateTime(2027, 3, 11, 0, 1)), 1);
    // Across the spring clock change and the end of February.
    expect(c.daysFrom(DateTime(2027, 2, 27, 22)), 13);
    expect(c.daysFrom(DateTime(2027, 3, 13)), -1);
    expectValueEquality(
      c,
      CountdownData(title: 'Urodziny mamy', date: DateTime(2027, 3, 12)),
      [
        CountdownData(title: 'Urodziny taty', date: DateTime(2027, 3, 12)),
        CountdownData(title: 'Urodziny mamy', date: DateTime(2027, 3, 13)),
      ],
    );
  });

  test('SeriesPoint and MetricSeriesData: value equality', () {
    expectValueEquality(SeriesPoint(d1, 80), SeriesPoint(d1, 80), [
      SeriesPoint(d2, 80),
      SeriesPoint(d1, 82.5),
    ]);
    expect(SeriesPoint(d1, 80).toString(), contains('80'));

    final f = Forecast([SeriesPoint(d2, 85)]);
    MetricSeriesData m({
      String label = 'Przysiad',
      String? unit = 'kg',
      List<SeriesPoint>? points,
      bool show = true,
      Forecast? forecast,
    }) => MetricSeriesData(
      label: label,
      unit: unit,
      points: points ?? [SeriesPoint(d1, 80)],
      showForecast: show,
      forecast: forecast,
    );
    expectValueEquality(m(forecast: f), m(forecast: f), [
      m(label: 'Martwy ciąg', forecast: f),
      m(unit: null, forecast: f),
      m(points: [SeriesPoint(d1, 81)], forecast: f),
      m(show: false, forecast: f),
      m(),
    ]);
  });

  test('StatData and SliderData: value equality', () {
    StatData s({double? value = 80, int streak = 2, List<bool>? last7}) =>
        StatData(
          value: value,
          unit: 'kg',
          label: 'Przysiad',
          streak: streak,
          last7: last7 ?? [false, true, true, false, false, true, true],
        );
    expectValueEquality(s(), s(), [
      s(value: 82),
      s(value: null),
      s(streak: 3),
      s(last7: List.filled(7, true)),
      const StatData(
        last7: [],
        streak: 2,
        value: 80,
        unit: 'lb',
        label: 'Przysiad',
      ),
    ]);
    expectValueEquality(const SliderData(6), const SliderData(6), [
      const SliderData(7),
      const SliderData(null),
    ]);
  });
}
