import { describe, it, expect } from '@ohos/hypium';
import {
  AnalysisOptions,
  ANALYSIS_ERROR_VARIABLE_NOT_X,
  ANALYSIS_ERROR_NOT_SUPPORTED,
  ANALYSIS_ERROR_TOO_COMPLEX,
  FEATURE_ALL,
} from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

export default function casErrorClassificationTest() {
  const provider = new SymbolicAnalysisProvider();

  describe('CasErrorClassification', () => {
    it('reports variable_is_not_x for non-x variables', 0, () => {
      expect(provider.analyze('x + y', new AnalysisOptions()).error)
        .assertEqual(ANALYSIS_ERROR_VARIABLE_NOT_X);
      expect(provider.analyze('sin(y)', new AnalysisOptions()).error)
        .assertEqual(ANALYSIS_ERROR_VARIABLE_NOT_X);
    });

    it('reports not_supported for inequalities and non-prefix equations', 0, () => {
      expect(provider.analyze('x < 1', new AnalysisOptions()).error)
        .assertEqual(ANALYSIS_ERROR_NOT_SUPPORTED);
      expect(provider.analyze('x = 1', new AnalysisOptions()).error)
        .assertEqual(ANALYSIS_ERROR_NOT_SUPPORTED);
    });

    it('still accepts y = f(x) prefixes', 0, () => {
      expect(provider.analyze('y = x^2', new AnalysisOptions()).error).assertEqual('');
      expect(provider.analyze('f(x) = x^2', new AnalysisOptions()).error).assertEqual('');
    });

    it('sets the too_complex feature bitmask on budget failure', 0, () => {
      const options = new AnalysisOptions();
      options.maxNodes = 1;
      const data = provider.analyze('x^2 + 1', options);
      expect(data.error).assertEqual(ANALYSIS_ERROR_TOO_COMPLEX);
      expect(data.tooComplex).assertEqual(FEATURE_ALL);
    });
  });
}
