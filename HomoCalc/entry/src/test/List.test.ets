import localUnitTest from './LocalUnit.test';
import calculatorEngineTest from './CalculatorEngine.test';
import unitConverterEngineTest from './UnitConverterEngine.test';
import dateCalcEngineTest from './DateCalcEngine.test';
import programmerEngineTest from './ProgrammerEngine.test';
import numberDisplayTest from './NumberDisplay.test';
import functionPlotterEngineTest from './FunctionPlotterEngine.test';

export default function testsuite() {
  localUnitTest();
  calculatorEngineTest();
  unitConverterEngineTest();
  dateCalcEngineTest();
  programmerEngineTest();
  numberDisplayTest();
  functionPlotterEngineTest();
}
