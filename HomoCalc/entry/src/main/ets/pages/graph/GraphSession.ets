import { EquationItem } from './EquationModel';
import { ParameterState } from '../../model/graph/Parameters';
import { Viewport } from '../../model/graph/Viewport';

/**
 * 绘图会话状态（仅内存）。
 *
 * Index 持有唯一实例，GraphingView 在 aboutToDisappear 时写回、aboutToAppear 时恢复，
 * 因此从侧边栏切换到其他模式再回来时，已输入的方程、当前方程、视口与绘图选项都还在。
 * 不做 Preferences 持久化：与标准/科学模式的会话一致，应用重启后清空。
 */
export class GraphSession {
  equations: EquationItem[] = [];
  /** 自定义参数（值 + 滑块范围），与方程一起跨模式保留 */
  parameters: ParameterState[] = [];
  nextId: number = 1;
  activeEquationId: number = 0;
  viewport: Viewport = new Viewport(-10, 10, -10, 10);
  /** 1=弧度 2=角度 3=百分度 */
  trigUnit: number = 1;
  lineWidth: number = 2;
  matchAppTheme: boolean = false;
  autoFitView: boolean = false;
  /** 是否已经创建过绘图会话（区分「首次进入」与「恢复空列表」） */
  initialized: boolean = false;
}
