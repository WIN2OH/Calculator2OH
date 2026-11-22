import calculatorEngineTest from './CalculatorEngine.test';
import decimalTest from './Decimal.test';
import unitConverterEngineTest from './UnitConverterEngine.test';
import dateCalcEngineTest from './DateCalcEngine.test';
import programmerEngineTest from './ProgrammerEngine.test';
import numberDisplayTest from './NumberDisplay.test';
import functionPlotterEngineTest from './FunctionPlotterEngine.test';
import casRationalTest from './CasRational.test';
import casIntervalSetTest from './CasIntervalSet.test';
import casParserTest from './CasParser.test';
import casNumericProviderTest from './CasNumericProvider.test';
import casFormatTest from './CasFormat.test';
import casPolynomialTest from './CasPolynomial.test';
import casPolynomialRootsTest from './CasPolynomialRoots.test';
import casSymbolicProviderTest from './CasSymbolicProvider.test';
import casDerivativeAnalysisTest from './CasDerivativeAnalysis.test';
import casDomainAnalysisTest from './CasDomainAnalysis.test';
import casSimplifierTest from './CasSimplifier.test';

export default function testsuite() {
  calculatorEngineTest();
  decimalTest();
  unitConverterEngineTest();
  dateCalcEngineTest();
  programmerEngineTest();
  numberDisplayTest();
  functionPlotterEngineTest();
  casRationalTest();
  casIntervalSetTest();
  casParserTest();
  casNumericProviderTest();
  casFormatTest();
  casPolynomialTest();
  casPolynomialRootsTest();
  casSymbolicProviderTest();
  casDerivativeAnalysisTest();
  casDomainAnalysisTest();
  casSimplifierTest();
}
