import { describe, it, expect } from '@ohos/hypium';
import { Token } from '../main/ets/model/FunctionPlotterEngine';
import {
  inequalityBoundaryTokens,
  inequalityVerticalBoundaryTokens
} from '../main/ets/model/graph/InequalityBoundary';

const Y: Token = new Token('variable', 'y');
const X: Token = new Token('variable', 'x');
const TWO: Token = new Token('number', '2');
const THREE: Token = new Token('number', '3');
const POW: Token = new Token('operator', '^');
const PLUS: Token = new Token('operator', '+');

function values(tokens: Token[]): string {
  let text: string = '';
  for (let i = 0; i < tokens.length; i++) {
    text += tokens[i].value;
  }
  return text;
}

/** 不等式边界识别：y 型边界（含对称写法）与 x 型竖直边界。 */
export default function graphInequalityTest() {
  describe('GraphInequality', () => {
    it('uses the right side as boundary for y > f(x)', 0, () => {
      const boundary: Token[] = inequalityBoundaryTokens([Y], [X, POW, TWO]);
      expect(boundary.length).assertEqual(3);
      expect(values(boundary)).assertEqual('x^2');
    });

    it('uses the left side as boundary for f(x) < y', 0, () => {
      const boundary: Token[] = inequalityBoundaryTokens([X, POW, TWO], [Y]);
      expect(boundary.length).assertEqual(3);
      expect(values(boundary)).assertEqual('x^2');
    });

    it('uses a constant side for y <= c', 0, () => {
      const boundary: Token[] = inequalityBoundaryTokens([Y], [THREE]);
      expect(boundary.length).assertEqual(1);
      expect(boundary[0].value).assertEqual('3');
    });

    it('skips inequalities with y on both sides', 0, () => {
      expect(inequalityBoundaryTokens([Y], [Y, PLUS, X]).length).assertEqual(0);
      expect(inequalityBoundaryTokens([Y, PLUS, X], [Y]).length).assertEqual(0);
    });

    it('skips empty sides', 0, () => {
      expect(inequalityBoundaryTokens([Y], []).length).assertEqual(0);
      expect(inequalityBoundaryTokens([], [Y]).length).assertEqual(0);
    });

    it('finds the vertical boundary for x < c', 0, () => {
      const boundary: Token[] = inequalityVerticalBoundaryTokens([X], [THREE]);
      expect(boundary.length).assertEqual(1);
      expect(boundary[0].value).assertEqual('3');
    });

    it('finds the vertical boundary for c > x', 0, () => {
      const boundary: Token[] = inequalityVerticalBoundaryTokens([THREE], [X]);
      expect(boundary.length).assertEqual(1);
      expect(boundary[0].value).assertEqual('3');
    });

    it('does not treat y inequalities as vertical boundaries', 0, () => {
      expect(inequalityVerticalBoundaryTokens([X], [Y]).length).assertEqual(0);
    });

    it('does not treat x^2 < y as a vertical boundary', 0, () => {
      expect(inequalityVerticalBoundaryTokens([X, POW, TWO], [Y]).length).assertEqual(0);
    });
  });
}
