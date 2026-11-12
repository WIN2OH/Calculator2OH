import localUnitTest from './LocalUnit.test';
import calculatorEngineTest from './CalculatorEngine.test';
import unitConverterEngineTest from './UnitConverterEngine.test';
import dateCalcEngineTest from './DateCalcEngine.test';
import programmerEngineTest from './ProgrammerEngine.test';

export default function testsuite() {
  localUnitTest();
  calculatorEngineTest();
  unitConverterEngineTest();
  dateCalcEngineTest();
  programmerEngineTest();
}
