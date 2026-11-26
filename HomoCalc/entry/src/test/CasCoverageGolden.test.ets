import { describe, it, expect } from '@ohos/hypium';
import {
  AnalysisOptions,
  GraphAnalysisData,
} from '../main/ets/model/cas/Types';
import { SymbolicAnalysisProvider } from '../main/ets/model/cas/SymbolicAnalysisProvider';

/**
 * CAS 覆盖面金表（字段精确 / 数值 / 缺失）。
 *
 * 现有测试只锁「管道聚类」（CasDispatchOrder），没有任何测试表达
 * 「这个表达式在这个字段上应该是精确的」。金表把当前覆盖面钉住：
 * 每个规范表达式声明每个面板字段的结果来源——
 *   - exact  ：符号文本覆盖（周期族、arctan 族、精确值域文本等）；
 *   - numeric：没有文本覆盖，页面按数值字段排版（可能来自解析族的精确区间，
 *              也可能是 ±100 采样，本表不区分，只看结果形态）；
 *   - absent ：该字段没有结果（无法确定 / 无此项）。
 * 新增或放宽分析族时先改这张表：某个字段从 exact 退化为 numeric 会立刻失败。
 */

const MODE_EXACT: string = 'exact';
const MODE_NUMERIC: string = 'numeric';
const MODE_ABSENT: string = 'absent';

/** 单个字段的金标准 */
class FieldGolden {
  readonly mode: string;
  readonly text: string;

  constructor(mode: string, text: string) {
    this.mode = mode;
    this.text = text;
  }

  static exact(text: string): FieldGolden {
    return new FieldGolden(MODE_EXACT, text);
  }

  static numeric(): FieldGolden {
    return new FieldGolden(MODE_NUMERIC, '');
  }

  static absent(): FieldGolden {
    return new FieldGolden(MODE_ABSENT, '');
  }
}

/** 一条覆盖记录：表达式 → 每个面板字段的形态 */
class CoverageGolden {
  readonly expression: string;
  readonly domain: FieldGolden;
  readonly range: FieldGolden;
  readonly zeros: FieldGolden;
  readonly maximum: FieldGolden;
  readonly minimum: FieldGolden;
  readonly monotone: FieldGolden;
  readonly period: FieldGolden;
  readonly parity: string;

  constructor(expression: string, domain: FieldGolden, range: FieldGolden,
    zeros: FieldGolden, maximum: FieldGolden, minimum: FieldGolden,
    monotone: FieldGolden, period: FieldGolden, parity: string) {
    this.expression = expression;
    this.domain = domain;
    this.range = range;
    this.zeros = zeros;
    this.maximum = maximum;
    this.minimum = minimum;
    this.monotone = monotone;
    this.period = period;
    this.parity = parity;
  }
}

/** 当前覆盖面金表（顺序：基础三角 → 外层变换 → 复合 → 初等/有理 → 采样边界） */
const GOLDEN_CASES: CoverageGolden[] = [
      new CoverageGolden('sin(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-1, 1]'),
        FieldGolden.exact('x = πn₁, n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + π/2, 1), n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + 3π/2, −1), n₁ ∈ ℤ'),
        FieldGolden.exact('(2πn₁ + π/2, 2πn₁ + 3π/2), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'odd'),
      new CoverageGolden('cos(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-1, 1]'),
        FieldGolden.exact('x = π/2 + πn₁, n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁, 1), n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + π, −1), n₁ ∈ ℤ'),
        FieldGolden.exact('(2πn₁, 2πn₁ + π), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'even'),
      new CoverageGolden('tan(x)',
        FieldGolden.exact('x ≠ π/2 + πn₁, n₁ ∈ ℤ'), FieldGolden.exact('y ∈ ℝ'),
        FieldGolden.exact('x = πn₁, n₁ ∈ ℤ'), FieldGolden.exact('∅'), FieldGolden.exact('∅'),
        FieldGolden.exact('(πn₁ − π/2, πn₁ + π/2), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'odd'),
      new CoverageGolden('sec(x)',
        FieldGolden.exact('x ≠ π/2 + πn₁, n₁ ∈ ℤ'), FieldGolden.exact('y ∈ (-∞, -1] ∪ [1, ∞)'),
        FieldGolden.exact('∅'), FieldGolden.exact('(2πn₁ + π, −1), n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁, 1), n₁ ∈ ℤ'),
        FieldGolden.exact('(2πn₁, 2πn₁ + π/2), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'even'),
      new CoverageGolden('csc(x)',
        FieldGolden.exact('x ≠ πn₁, n₁ ∈ ℤ'), FieldGolden.exact('y ∈ (-∞, -1] ∪ [1, ∞)'),
        FieldGolden.exact('∅'), FieldGolden.exact('(2πn₁ + π/2, 1), n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + 3π/2, −1), n₁ ∈ ℤ'),
        FieldGolden.exact('(2πn₁, 2πn₁ + π/2), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'odd'),
      new CoverageGolden('cot(x)',
        FieldGolden.exact('x ≠ πn₁, n₁ ∈ ℤ'), FieldGolden.exact('y ∈ ℝ'),
        FieldGolden.exact('x = π/2 + πn₁, n₁ ∈ ℤ'), FieldGolden.exact('∅'), FieldGolden.exact('∅'),
        FieldGolden.exact('(πn₁, πn₁ + π), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'odd'),
      new CoverageGolden('sin(2*x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-1, 1]'),
        FieldGolden.exact('x = πn₁/2, n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 1)/4, 1), n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 3)/4, −1), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(4n₁ + 1)/4, π(4n₁ + 3)/4), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'odd'),
      new CoverageGolden('sin(x+pi/4)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-1, 1]'),
        FieldGolden.exact('x = π(4n₁ − 1)/4, n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ + 1)/4, 1), n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ + 5)/4, −1), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(8n₁ + 1)/4, π(8n₁ + 5)/4), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('sin(pi*x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-1, 1]'),
        FieldGolden.exact('x = n₁, n₁ ∈ ℤ'), FieldGolden.exact('(2n₁ + 1/2, 1), n₁ ∈ ℤ'), FieldGolden.exact('(2n₁ + 3/2, −1), n₁ ∈ ℤ'),
        FieldGolden.exact('(2n₁ + 1/2, 2n₁ + 3/2), n₁ ∈ ℤ'), FieldGolden.exact('2'), 'odd'),
      new CoverageGolden('sin(sqrt(2)*x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-1, 1]'),
        FieldGolden.exact('x = π√2n₁/2, n₁ ∈ ℤ'), FieldGolden.exact('(π√2n₁ + π√2/4, 1), n₁ ∈ ℤ'), FieldGolden.exact('(π√2n₁ + 3π√2/4, −1), n₁ ∈ ℤ'),
        FieldGolden.exact('(π√2n₁ + π√2/4, π√2n₁ + 3π√2/4), n₁ ∈ ℤ'), FieldGolden.exact('π√2'), 'odd'),
      new CoverageGolden('sin(x+e)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-1, 1]'),
        FieldGolden.exact('x = πn₁ − e, n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 1)/2 − e, 1), n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 3)/2 − e, −1), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(4n₁ + 1)/2 − e, π(4n₁ + 3)/2 − e), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('sin(x)^2',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [0, 1]'),
        FieldGolden.exact('x = πn₁, n₁ ∈ ℤ'), FieldGolden.exact('(π(2n₁ + 1)/2, 1), n₁ ∈ ℤ'), FieldGolden.exact('(πn₁, 0), n₁ ∈ ℤ'),
        FieldGolden.exact('(πn₁, π(2n₁ + 1)/2), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'even'),
      new CoverageGolden('2*sin(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.numeric(),
        FieldGolden.exact('x = πn₁, n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + π/2, 2), n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + 3π/2, −2), n₁ ∈ ℤ'),
        FieldGolden.exact('(2πn₁ + π/2, 2πn₁ + 3π/2), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'odd'),
      new CoverageGolden('sin(x)+1',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.numeric(),
        FieldGolden.exact('(2πn₁ + 3π/2, 0), n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + π/2, 2), n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + 3π/2, 0), n₁ ∈ ℤ'),
        FieldGolden.exact('(2πn₁ + π/2, 2πn₁ + 3π/2), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('-2*cos(x)+1',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.exact('(2πn₁ + π, 3), n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁, −1), n₁ ∈ ℤ'),
        FieldGolden.exact('(2πn₁, 2πn₁ + π), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('abs(sin(x))',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.numeric(),
        FieldGolden.exact('x = πn₁, n₁ ∈ ℤ'), FieldGolden.exact('(π/2 + πn₁, 1), n₁ ∈ ℤ'), FieldGolden.exact('(πn₁, 0), n₁ ∈ ℤ'),
        FieldGolden.exact('(πn₁, π/2 + πn₁), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'even'),
      new CoverageGolden('abs(tan(x))',
        FieldGolden.exact('x ≠ π/2 + πn₁, n₁ ∈ ℤ'), FieldGolden.numeric(),
        FieldGolden.exact('x = πn₁, n₁ ∈ ℤ'), FieldGolden.exact('∅'), FieldGolden.exact('(πn₁, 0), n₁ ∈ ℤ'),
        FieldGolden.exact('(πn₁, π/2 + πn₁), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'even'),
      new CoverageGolden('sin(x)+cos(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-√2, √2]'),
        FieldGolden.exact('x = π(4n₁ − 1)/4, n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ + 1)/4, √2), n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ + 5)/4, −√2), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(8n₁ + 1)/4, π(8n₁ + 5)/4), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('sin(x)-cos(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-√2, √2]'),
        FieldGolden.exact('x = π(4n₁ − 3)/4, n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ − 5)/4, √2), n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ − 1)/4, −√2), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(8n₁ − 5)/4, π(8n₁ − 1)/4), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('2*sin(x)+3*cos(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-√13, √13]'),
        FieldGolden.exact('x = πn₁ − arctan(3/2), n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 1)/2 − arctan(3/2), √13), n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 3)/2 − arctan(3/2), −√13), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(4n₁ + 1)/2 − arctan(3/2), π(4n₁ + 3)/2 − arctan(3/2)), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('sin(2*x)+cos(2*x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-√2, √2]'),
        FieldGolden.exact('x = π(4n₁ − 1)/8, n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ + 1)/8, √2), n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ + 5)/8, −√2), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(8n₁ + 1)/8, π(8n₁ + 5)/8), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'neither'),
      new CoverageGolden('sin(x)*cos(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-0.5, 0.5]'),
        FieldGolden.exact('x = πn₁/2, n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 1)/4, 0.5), n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 3)/4, −0.5), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(4n₁ + 1)/4, π(4n₁ + 3)/4), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'odd'),
      new CoverageGolden('sin(2*x)+2*cos(2*x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-√5, √5]'),
        FieldGolden.exact('x = πn₁/2 − arctan(2)/2, n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 1)/4 − arctan(2)/2, √5), n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 3)/4 − arctan(2)/2, −√5), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(4n₁ + 1)/4 − arctan(2)/2, π(4n₁ + 3)/4 − arctan(2)/2), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'neither'),
      new CoverageGolden('sqrt(3)*sin(x)+cos(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-2, 2]'),
        FieldGolden.exact('x = π(6n₁ − 1)/6, n₁ ∈ ℤ'), FieldGolden.exact('(π(6n₁ + 1)/3, 2), n₁ ∈ ℤ'), FieldGolden.exact('(π(6n₁ + 4)/3, −2), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(6n₁ + 1)/3, π(6n₁ + 4)/3), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('sqrt(x)',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.absent(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.absent(), 'neither'),
      new CoverageGolden('ln(x)',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.absent(), FieldGolden.absent(),
        FieldGolden.numeric(), FieldGolden.absent(), 'neither'),
      new CoverageGolden('e^x',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('∅'), FieldGolden.absent(), FieldGolden.absent(),
        FieldGolden.numeric(), FieldGolden.absent(), 'neither'),
      new CoverageGolden('exp(x)',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('∅'), FieldGolden.absent(), FieldGolden.absent(),
        FieldGolden.numeric(), FieldGolden.absent(), 'neither'),
      new CoverageGolden('sqrt(x^2+1)',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('∅'), FieldGolden.absent(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.absent(), 'even'),
      new CoverageGolden('ln(sin(x)+1)',
        FieldGolden.exact('x ≠ π(4n₁ − 1)/2, n₁ ∈ ℤ'), FieldGolden.exact('(-∞, ln 2]'),
        FieldGolden.exact('x = πn₁, n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 1)/2, ln 2), n₁ ∈ ℤ'), FieldGolden.exact('∅'),
        FieldGolden.exact('(π(4n₁ − 1)/2, π(4n₁ + 1)/2), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('ln(cos(x)-1)',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.absent(), FieldGolden.absent(), FieldGolden.absent(),
        FieldGolden.absent(), FieldGolden.absent(), 'error'),
      new CoverageGolden('x^2',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('x = 0'), FieldGolden.absent(), FieldGolden.exact('(0, 0)'),
        FieldGolden.exact('(−∞, 0)'), FieldGolden.absent(), 'even'),
      new CoverageGolden('x^2-2',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('x = −√2'), FieldGolden.absent(), FieldGolden.exact('(0, −2)'),
        FieldGolden.exact('(−∞, 0)'), FieldGolden.absent(), 'even'),
      new CoverageGolden('2*x^2-2*x-1',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('x = (1 − √3)/2'), FieldGolden.absent(), FieldGolden.exact('(1/2, −3/2)'),
        FieldGolden.exact('(−∞, 1/2)'), FieldGolden.absent(), 'neither'),
      new CoverageGolden('1/x',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('∅'), FieldGolden.absent(), FieldGolden.absent(),
        FieldGolden.exact('(−∞, 0)'), FieldGolden.absent(), 'odd'),
      new CoverageGolden('(x^2+1)/(x-1)',
        FieldGolden.numeric(), FieldGolden.exact('y ∈ (−∞, 2 - 2√2] ∪ [2 + 2√2, ∞)'),
        FieldGolden.exact('∅'), FieldGolden.exact('(1 − √2, 2 − 2√2)'), FieldGolden.exact('(1 + √2, 2 + 2√2)'),
        FieldGolden.exact('(−∞, 1 − √2)'), FieldGolden.absent(), 'neither'),
      new CoverageGolden('atan(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ (-π/2, π/2)'),
        FieldGolden.exact('x = 0'), FieldGolden.exact('∅'), FieldGolden.exact('∅'),
        FieldGolden.exact('(-∞, ∞)'), FieldGolden.absent(), 'odd'),
      new CoverageGolden('e^(x^2)',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('∅'), FieldGolden.absent(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.absent(), 'even'),
      new CoverageGolden('e^x*sin(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ ℝ'),
        FieldGolden.exact('x = πn₁, n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + 3π/4, √2e^(2πn₁ + 3π/4)/2), n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁ + 7π/4, −√2e^(2πn₁ + 7π/4)/2), n₁ ∈ ℤ'),
        FieldGolden.exact('(2πn₁ + 3π/4, 2πn₁ + 7π/4), n₁ ∈ ℤ'), FieldGolden.absent(), 'neither'),
      new CoverageGolden('sin(tan(x))',
        FieldGolden.exact('x ≠ πn₁ + π/2, ∀n₁ ∈ ℤ'), FieldGolden.numeric(),
        FieldGolden.exact('x = arctan(πm₁) + πn₁, m₁, n₁ ∈ ℤ'), FieldGolden.exact('(arctan(π(4m₁ + 1)/2) + πn₁, 1), m₁, n₁ ∈ ℤ'), FieldGolden.exact('(arctan(π(4m₁ + 3)/2) + πn₁, −1), m₁, n₁ ∈ ℤ'),
        FieldGolden.exact('(arctan(π(4m₁ − 1)/2) + πn₁, arctan(π(4m₁ + 1)/2) + πn₁), m₁, n₁ ∈ ℤ'), FieldGolden.exact('π'), 'odd'),
      new CoverageGolden('sin(sin(x))',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('x = πn₁, n₁ ∈ ℤ'), FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('(2πn₁ + π/2, 2πn₁ + 3π/2), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'odd'),
      new CoverageGolden('sin(x)+cos(x)+1',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [1 - √2, 1 + √2]'),
        FieldGolden.numeric(), FieldGolden.exact('(π(8n₁ + 1)/4, 1 + √2), n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ + 5)/4, 1 − √2), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(8n₁ + 1)/4, π(8n₁ + 5)/4), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('sin(x+pi/4)+cos(x+pi/4)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-√2, √2]'),
        FieldGolden.exact('x = π(2n₁ − 1)/2, n₁ ∈ ℤ'), FieldGolden.exact('(2πn₁, √2), n₁ ∈ ℤ'), FieldGolden.exact('(π(2n₁ + 1), −√2), n₁ ∈ ℤ'),
        FieldGolden.exact('(2πn₁, π(2n₁ + 1)), n₁ ∈ ℤ'), FieldGolden.exact('2π'), 'even'),
      new CoverageGolden('2/sqrt(3)*sin(x)+cos(x)',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.exact('2π'), 'neither'),
      new CoverageGolden('sin(x)*cos(x)+1',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [0.5, 1.5]'),
        FieldGolden.exact('∅'), FieldGolden.exact('(π(4n₁ + 1)/4, 1.5), n₁ ∈ ℤ'), FieldGolden.exact('(π(4n₁ + 3)/4, 0.5), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(4n₁ + 1)/4, π(4n₁ + 3)/4), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'neither'),
      new CoverageGolden('x*sin(x)',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.absent(), 'even'),
      new CoverageGolden('sin(x)*sin(x)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [0, 1]'),
        FieldGolden.exact('(πn₁, 0), n₁ ∈ ℤ'), FieldGolden.exact('(π(2n₁ − 1)/2, 1), n₁ ∈ ℤ'),
        FieldGolden.exact('(πn₁, 0), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(2n₁ − 1)/2, πn₁), n₁ ∈ ℤ'), FieldGolden.exact('π'), 'even'),
      new CoverageGolden('sin(x/2)+cos(x/2)',
        FieldGolden.exact('x ∈ ℝ'), FieldGolden.exact('y ∈ [-√2, √2]'),
        FieldGolden.exact('x = π(4n₁ − 1)/2, n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ + 1)/2, √2), n₁ ∈ ℤ'), FieldGolden.exact('(π(8n₁ + 5)/2, −√2), n₁ ∈ ℤ'),
        FieldGolden.exact('(π(8n₁ + 1)/2, π(8n₁ + 5)/2), n₁ ∈ ℤ'), FieldGolden.exact('4π'), 'neither'),
      new CoverageGolden('atan(x^2)',
        FieldGolden.numeric(), FieldGolden.exact('y ∈ [0, π/2)'),
        FieldGolden.numeric(), FieldGolden.absent(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.absent(), 'even'),
      new CoverageGolden('asin(x^2)',
        FieldGolden.numeric(), FieldGolden.exact('y ∈ [0, π/2]'),
        FieldGolden.numeric(), FieldGolden.absent(), FieldGolden.numeric(),
        FieldGolden.numeric(), FieldGolden.absent(), 'even'),
      new CoverageGolden('(x^2-1)/(x-2)',
        FieldGolden.numeric(), FieldGolden.exact('y ∈ (−∞, 4 - 2√3] ∪ [4 + 2√3, ∞)'),
        FieldGolden.exact('x = −1'), FieldGolden.exact('(2 − √3, 4 − 2√3)'),
        FieldGolden.exact('(2 + √3, 4 + 2√3)'),
        FieldGolden.exact('(−∞, 2 − √3)'), FieldGolden.absent(), 'neither'),
      new CoverageGolden('x^3-2*x^2-3*x+2',
        FieldGolden.numeric(), FieldGolden.numeric(),
        FieldGolden.exact('x = (2 − √13 cos(arccos(8√13/169)/3) − √39 sin(arccos(8√13/169)/3))/3'),
        FieldGolden.exact('((2 − √13)/3, (−16 + 26√13)/27)'),
        FieldGolden.exact('((2 + √13)/3, (−16 − 26√13)/27)'),
        FieldGolden.exact('(−∞, (2 − √13)/3)'), FieldGolden.absent(), 'neither'),];

function arrayGolden(texts: string[] | null, numericLength: number): FieldGolden {
  if (texts !== null) {
    return texts.length === 0 ? FieldGolden.exact('∅') : FieldGolden.exact(texts[0]);
  }
  return numericLength > 0 ? FieldGolden.numeric() : FieldGolden.absent();
}

function domainOf(data: GraphAnalysisData): FieldGolden {
  const overrides = data.overrides;
  if (overrides !== null && overrides.domain.length > 0) {
    return FieldGolden.exact(overrides.domain);
  }
  return data.domain !== null ? FieldGolden.numeric() : FieldGolden.absent();
}

function rangeOf(data: GraphAnalysisData): FieldGolden {
  const overrides = data.overrides;
  if (overrides !== null && overrides.range.length > 0) {
    return FieldGolden.exact(overrides.range);
  }
  return data.range !== null ? FieldGolden.numeric() : FieldGolden.absent();
}

function zerosOf(data: GraphAnalysisData): FieldGolden {
  const overrides = data.overrides;
  return arrayGolden(overrides === null ? null : overrides.xIntercepts, data.xIntercepts.length);
}

function maximumOf(data: GraphAnalysisData): FieldGolden {
  const overrides = data.overrides;
  return arrayGolden(overrides === null ? null : overrides.maxima, data.maxima.length);
}

function minimumOf(data: GraphAnalysisData): FieldGolden {
  const overrides = data.overrides;
  return arrayGolden(overrides === null ? null : overrides.minima, data.minima.length);
}

function monotoneOf(data: GraphAnalysisData): FieldGolden {
  const overrides = data.overrides;
  if (overrides !== null && overrides.monotoneRows !== null) {
    return overrides.monotoneRows.length === 0 ? FieldGolden.exact('∅')
      : FieldGolden.exact(overrides.monotoneRows[0].interval);
  }
  return data.monotone.length > 0 ? FieldGolden.numeric() : FieldGolden.absent();
}

function periodOf(data: GraphAnalysisData): FieldGolden {
  const overrides = data.overrides;
  if (overrides !== null && overrides.periodicity.length > 0) {
    return FieldGolden.exact(overrides.periodicity);
  }
  return FieldGolden.absent();
}

function assertGolden(actual: FieldGolden, expected: FieldGolden, label: string): void {
  expect(label + ' => ' + actual.mode).assertEqual(label + ' => ' + expected.mode);
  if (expected.mode === MODE_EXACT) {
    expect(actual.text).assertEqual(expected.text);
  }
}

export default function casCoverageGoldenTest() {
  const provider = new SymbolicAnalysisProvider();
  const options = new AnalysisOptions();

  describe('CasCoverageGolden', () => {
    it('pins the exact/numeric/absent state of every panel field', 0, () => {
      for (let i = 0; i < GOLDEN_CASES.length; i++) {
        const golden: CoverageGolden = GOLDEN_CASES[i];
        const data: GraphAnalysisData = provider.analyze(golden.expression, options);
        assertGolden(domainOf(data), golden.domain, golden.expression + ' domain');
        assertGolden(rangeOf(data), golden.range, golden.expression + ' range');
        assertGolden(zerosOf(data), golden.zeros, golden.expression + ' zeros');
        assertGolden(maximumOf(data), golden.maximum, golden.expression + ' maximum');
        assertGolden(minimumOf(data), golden.minimum, golden.expression + ' minimum');
        assertGolden(monotoneOf(data), golden.monotone, golden.expression + ' monotone');
        assertGolden(periodOf(data), golden.period, golden.expression + ' period');
        expect(golden.expression + ' parity => ' + data.parity)
          .assertEqual(golden.expression + ' parity => ' + golden.parity);
      }
    });

    it('covers the combination and product families added in this round', 0, () => {
      const required: string[] = [
        'sin(x)+cos(x)', '2*sin(x)+3*cos(x)', 'sqrt(3)*sin(x)+cos(x)',
        'sin(2*x)+2*cos(2*x)', 'sin(x)*cos(x)', 'sin(x)*sin(x)',
      ];
      for (let i = 0; i < required.length; i++) {
        let found: boolean = false;
        for (let j = 0; j < GOLDEN_CASES.length; j++) {
          if (GOLDEN_CASES[j].expression === required[i]) {
            found = true;
            break;
          }
        }
        expect('golden covers ' + required[i] + ' => ' + found).assertEqual(
          'golden covers ' + required[i] + ' => true');
      }
    });
  });
}
