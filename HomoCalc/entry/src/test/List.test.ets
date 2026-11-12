import localUnitTest from './LocalUnit.test';
import calculatorEngineTest from './CalculatorEngine.test';

export default function testsuite() {
  localUnitTest();
  calculatorEngineTest();
}