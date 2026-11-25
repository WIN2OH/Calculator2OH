import { describe, it, expect } from '@ohos/hypium';
import { createDefaultAnalysisPipeline } from '../main/ets/model/cas/AnalysisPipeline';
import { CasParser } from '../main/ets/model/cas/Parser';
import { simplify } from '../main/ets/model/cas/Simplifier';
import { ExprNode } from '../main/ets/model/cas/Ast';
import { AnalysisOptions, GraphAnalysisData } from '../main/ets/model/cas/Types';

/**
 * 分析管道注册表测试（阶段 1）。
 *
 * 锁定两件事：
 *   1. 规则名与顺序——顺序即优先级，重排会改变面板文本；
 *   2. 每个已注册族都有一个能命中的样例，且有理函数/多项式不由管道处理。
 * 新增一族时这张表必须同步更新，否则测试会失败，逼迫作者显式决定优先级。
 */

const EXPECTED_RULES: string[] = [
  'trig',
  'trig-power',
  'exponential',
  'exponential-trig',
  'elementary',
  'inverse',
  'quadratic-radical',
  'higher-radical',
  'quadratic-log-exp',
  'high-degree-log-exp',
  'composite-log-exp',
];

const FAMILY_SAMPLES: string[] = [
  'sin(x)',
  '(sin(x))^2',
  '2^x',
  'e^x*sin(x)',
  'sqrt(x)',
  'asin(x)',
  'sqrt(x^2+1)',
  'sqrt(x^3+1)',
  'ln(x^2+1)',
  'ln(x^3+1)',
  'ln(sin(x))',
];

function parseSimplified(expression: string): ExprNode | null {
  const parser = new CasParser();
  let node: ExprNode | null = parser.parse(expression);
  if (node === null) {
    return null;
  }
  try {
    return simplify(node);
  } catch (error) {
    return node;
  }
}

export default function casAnalysisPipelineTest() {
  describe('CasAnalysisPipeline', () => {
    it('registers the ten analyzer families in priority order', 0, () => {
      const names: string[] = createDefaultAnalysisPipeline().ruleNames();
      expect(names.join(',')).assertEqual(EXPECTED_RULES.join(','));
    });

    it('matches one representative sample per registered family', 0, () => {
      const pipeline = createDefaultAnalysisPipeline();
      const options = new AnalysisOptions();
      const failures: string[] = [];
      for (let i = 0; i < FAMILY_SAMPLES.length; i++) {
        const node: ExprNode | null = parseSimplified(FAMILY_SAMPLES[i]);
        if (node === null) {
          failures.push(FAMILY_SAMPLES[i] + ': parse failed');
          continue;
        }
        const result: GraphAnalysisData | null = pipeline.run(node, options);
        if (result === null) {
          failures.push(FAMILY_SAMPLES[i] + ': no registered rule matched');
        }
      }
      expect(failures.join('\n')).assertEqual('');
    });

    it('leaves rational and polynomial expressions to the later stages', 0, () => {
      const pipeline = createDefaultAnalysisPipeline();
      const options = new AnalysisOptions();
      const samples: string[] = ['1/x', 'x^2', '(x^2-1)/(x-2)', 'x^3'];
      const failures: string[] = [];
      for (let i = 0; i < samples.length; i++) {
        const node: ExprNode | null = parseSimplified(samples[i]);
        if (node === null) {
          failures.push(samples[i] + ': parse failed');
          continue;
        }
        const result: GraphAnalysisData | null = pipeline.run(node, options);
        if (result !== null) {
          failures.push(samples[i] + ': pipeline should return null for rational input');
        }
      }
      expect(failures.join('\n')).assertEqual('');
    });
  });
}
