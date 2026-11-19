/**
 * 引擎输出文本的本地化解析。
 *
 * model/ 下的引擎保持纯 TypeScript（无 ArkUI / $r 依赖，可在 Node 下直接运行），
 * 对用户可见的错误文本输出稳定令牌；本函数在视图层把令牌映射为本地化资源。
 * 非令牌值原样返回。
 */
export function resolveEngineDisplay(value: string): ResourceStr {
  switch (value) {
    case 'ERR_DIV_BY_ZERO':
      return $r('app.string.err_div_by_zero');
    case 'ERR_INVALID_INPUT':
      return $r('app.string.err_invalid_input');
    case 'ERR_SYNTAX':
      return $r('app.string.err_syntax');
    default:
      return value;
  }
}
