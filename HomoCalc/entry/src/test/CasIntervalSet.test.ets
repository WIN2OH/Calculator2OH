import { describe, it, expect } from '@ohos/hypium';
import { Interval, IntervalSet } from '../main/ets/model/cas/IntervalSet';

export default function casIntervalSetTest() {
  describe('CasIntervalSet', () => {
    it('merges overlapping closed intervals', 0, () => {
      const set = IntervalSet.closed(0, 2).union(IntervalSet.closed(1, 3));
      expect(set.toString()).assertEqual('[0, 3]');
      expect(set.intervalCount()).assertEqual(1);
    });

    it('merges touching intervals when the shared endpoint is included', 0, () => {
      expect(IntervalSet.closed(0, 1).union(IntervalSet.closed(1, 2)).toString()).assertEqual('[0, 2]');
      expect(IntervalSet.open(0, 1).union(IntervalSet.closed(1, 2)).toString()).assertEqual('(0, 2]');
      expect(IntervalSet.closed(0, 1).union(IntervalSet.open(1, 2)).toString()).assertEqual('[0, 2)');
    });

    it('keeps a gap when neither side includes the shared endpoint', 0, () => {
      expect(IntervalSet.open(0, 1).union(IntervalSet.open(1, 2)).toString())
        .assertEqual('(0, 1) ∪ (1, 2)');
    });

    it('keeps disjoint intervals sorted', 0, () => {
      const set = IntervalSet.closed(2, 3).union(IntervalSet.closed(0, 1));
      expect(set.toString()).assertEqual('[0, 1] ∪ [2, 3]');
    });

    it('intersects intervals', 0, () => {
      expect(IntervalSet.closed(0, 2).intersect(IntervalSet.closed(1, 3)).toString())
        .assertEqual('[1, 2]');
      expect(IntervalSet.closed(0, 1).intersect(IntervalSet.closed(1, 2)).toString())
        .assertEqual('[1, 1]');
    });

    it('handles open boundaries in intersection', 0, () => {
      expect(IntervalSet.open(0, 2).intersect(IntervalSet.closed(2, 3)).isEmpty()).assertTrue();
      expect(IntervalSet.closed(0, 2).intersect(IntervalSet.open(2, 3)).isEmpty()).assertTrue();
    });

    it('computes complements', 0, () => {
      expect(IntervalSet.closed(0, 2).complement().toString())
        .assertEqual('(−∞, 0) ∪ (2, ∞)');
      expect(IntervalSet.open(0, 2).complement().toString())
        .assertEqual('(−∞, 0] ∪ [2, ∞)');
      expect(IntervalSet.empty().complement().isAll()).assertTrue();
      expect(IntervalSet.all().complement().isEmpty()).assertTrue();
    });

    it('complements a single point', 0, () => {
      expect(IntervalSet.point(1).complement().toString()).assertEqual('(−∞, 1) ∪ (1, ∞)');
    });

    it('tests membership with open/closed endpoints', 0, () => {
      const set = IntervalSet.closed(0, 1);
      expect(set.contains(0)).assertTrue();
      expect(set.contains(1)).assertTrue();
      expect(set.contains(0.5)).assertTrue();
      expect(set.contains(1.5)).assertFalse();
      expect(IntervalSet.open(0, 1).contains(0)).assertFalse();
      expect(IntervalSet.point(2).contains(2)).assertTrue();
      expect(IntervalSet.point(2).contains(2.0001)).assertFalse();
    });

    it('normalizes unions with empty and all sets', 0, () => {
      const empty = IntervalSet.empty();
      const all = IntervalSet.all();
      expect(empty.union(IntervalSet.closed(0, 1)).toString()).assertEqual('[0, 1]');
      expect(all.union(IntervalSet.closed(0, 1)).isAll()).assertTrue();
      expect(empty.union(empty).isEmpty()).assertTrue();
      expect(empty.complement().toString()).assertEqual('ℝ');
    });

    it('compares interval sets for equality', 0, () => {
      expect(IntervalSet.closed(0, 2).equals(IntervalSet.closed(0, 2))).assertTrue();
      expect(IntervalSet.closed(0, 2).equals(IntervalSet.open(0, 2))).assertFalse();
      expect(IntervalSet.all().equals(IntervalSet.all())).assertTrue();
      expect(new Interval(0, 1, true, false).isPoint()).assertFalse();
    });
  });
}
