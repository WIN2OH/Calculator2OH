import abilityTest from './Ability.test';
import calculatorEngineTest from '../../../test/CalculatorEngine.test';
import unitConverterEngineTest from '../../../test/UnitConverterEngine.test';
import dateCalcEngineTest from '../../../test/DateCalcEngine.test';
import programmerEngineTest from '../../../test/ProgrammerEngine.test';
import numberDisplayTest from '../../../test/NumberDisplay.test';
import functionPlotterEngineTest from '../../../test/FunctionPlotterEngine.test';

export default function testsuite() {
  abilityTest();
  calculatorEngineTest();
  unitConverterEngineTest();
  dateCalcEngineTest();
  programmerEngineTest();
  numberDisplayTest();
  functionPlotterEngineTest();
}