# DSH Skills

本目录存放 DeepSeek Harness (DSH) 的自定义技能文件。

## 目录结构

```
.dsh/skills/
├── README.md                                    # 本文件 - 目录说明和技能索引
├── harmonyos-sys-symbol-lookup.md               # HarmonyOS 符号查找技能
└── gitee-release.md                             # Gitee Release 自动发布（API 方式，无需浏览器）
```

## 技能索引

| 技能名称 | 文件 | 用途 | 适用场景 |
|---------|------|------|---------|
| HarmonyOS sys.symbol.* Lookup | `harmonyos-sys-symbol-lookup.md` | 快速查找 HarmonyOS SDK 中的图标符号名称 | ArkTS 开发中使用 `SymbolGlyph` 时查找正确的符号名称，避免反复编译试错 |
| Gitee Release 自动发布 | `gitee-release.md` | 通过 Gitee OpenAPI 自动创建 Release 并上传构建产物，无需浏览器 | 需要将版本/tag 发布为 Gitee 发行版并附带 `.hap` 等构建产物时 |

## 使用说明

### 技能文件格式

每个技能文件应包含以下部分：

1. **技能名称** - 清晰描述技能功能
2. **为什么需要这个技能** - 说明解决的问题和适用场景
3. **使用方法** - 具体的操作步骤和命令
4. **代码示例** - 实际使用示例
5. **参考信息** - 相关的错误码、替代方案等

### 添加新技能

1. 创建新的 Markdown 文件，使用小写加连字符的命名方式（如 `my-new-skill.md`）
2. 按照上述格式编写技能内容
3. 在本 README 的"技能索引"表格中添加条目
4. 如有多个相关技能，可考虑创建子目录进行分类

### 技能分类建议

当技能数量超过 5 个时，建议按功能分类创建子目录：

```
.dsh/skills/
├── README.md
├── harmonyos/           # HarmonyOS 开发相关技能
│   ├── symbol-lookup.md
│   └── component-patterns.md
├── build/               # 构建和部署相关技能
│   └── signing-setup.md
├── testing/             # 测试相关技能
│   └── unit-test-patterns.md
└── windows/             # Windows Calculator 参考实现相关技能
    └── xaml-analysis.md
```

## 与项目的关系

本目录中的技能主要服务于 `homocalc` 项目（Windows Calculator 到 HarmonyOS 的迁移项目）：

- **HarmonyOS 开发** - ArkTS/ArkUI 语法、API 使用、组件模式
- **构建部署** - DevEco CLI 使用、签名配置、设备调试
- **测试验证** - 单元测试、UI 测试、设备截图验证
- **参考对照** - Windows Calculator 源码分析和迁移映射

## 相关资源

- 项目主文档: `AGENTS.md`
- HarmonyOS 应用目录: `HomoCalc/`
- Windows 参考实现: `calculator/`
- DevEco CLI 文档: 运行 `devecocli --help` 或 `devecocli docs search <关键词>`
