# 项目 上下文

## 目的
WebShell 是一个 iOS 应用程序,使用 WKWebView 加载和显示 Web 内容,并实现自定义 URL 协议处理功能。该应用允许通过自定义 URL 协议(如 QuantumLink://)加载本地 HTML 资源,为 iOS 应用提供更灵活的 Web 内容加载方式。

## 技术栈
- **平台**: iOS 11.0+ (需要 WKURLSchemeHandler 支持)
- **开发环境**: Xcode 12.0+
- **编程语言**: Objective-C
- **核心框架**:
  - WebKit (WKWebView, WKURLSchemeHandler)
  - Foundation
  - UIKit
- **第三方库**:
  - WKWebViewJavascriptBridge (用于 JavaScript 与 iOS 原生代码的交互)

## 项目约定

### 代码风格
- **编程语言**: Objective-C
- **命名约定**:
  - 类名使用大驼峰 (PascalCase): `ViewController`, `SchemeHandler`
  - 方法名使用小驼峰 (camelCase): `webView:startURLSchemeTask:`
  - 常量使用 k 前缀: `kCustomURLScheme`
- **文件组织**:
  - 每个类对应一对 .h/.m 文件
  - Category 扩展使用 `ClassName+CategoryName.h/m` 命名
  - 相关文件分组在同一目录下(如 SchemeHandler/, JavascriptBridge/)
- **代码注释**:
  - 使用标准的 Objective-C 注释风格 (`//` 或 `/** */`)
  - 公共方法必须有头注释说明
  - 复杂逻辑需要行内注释
- **代码格式**:
  - 使用 #pragma mark 标记代码段(如 `#pragma mark - Add Observers`)
  - 文件末尾必须添加换行符
  - 使用恰当的缩进和空格增强可读性

### 架构模式
- **核心组件**:
  - **SchemeHandler**: 实现 WKURLSchemeHandler 协议,处理自定义 URL 请求
  - **WKWebView+SchemeHandler**: WKWebView 的 Category 扩展,用于 URL 协议处理
  - **WKWebViewJavascriptBridge**: JavaScript 桥接,支持双向通信
- **设计模式**:
  - 自定义协议模式: 使用自定义 URL scheme (QuantumLink://) 加载本地资源
  - 观察者模式: 使用 KVO 监听网页加载进度
  - 代理模式: 实现 WKNavigationDelegate 处理页面导航事件
- **资源加载**:
  - 本地资源通过自定义协议从 Bundle 中加载
  - 支持多种 MIME 类型的自动识别
  - 提供 CORS 支持 (Access-Control-Allow-Origin: *)
- **错误处理**:
  - 使用 try-catch 捕获异常
  - 提供适当的 HTTP 状态码 (200, 404, 415)
  - 错误信息记录到控制台

### 测试策略
- **当前状态**: 项目暂无正式的单元测试或集成测试
- **手动测试**:
  - 使用示例 HTML 资源进行功能验证
  - 测试自定义 URL 协议加载
  - 测试 JavaScript 桥接通信
- **建议**: 后续可考虑添加单元测试覆盖核心功能:
  - SchemeHandler 的资源加载逻辑
  - MIME 类型识别
  - JavaScript 桥接通信

### Git工作流
- **分支策略**: 当前使用单主分支 (main) 开发
- **提交约定**: 遵循 Conventional Commits 格式
  - `feat`: 新功能
  - `fix`: 缺陷修复
  - `chore`: 构建、工具或辅助变更
  - `style`: 代码格式变更(不影响功能)
  - `docs`: 文档更新
  - `refactor`: 代码重构
  - `perf`: 性能优化
  - `test`: 测试相关
- **提交信息格式**:
  ```
  <type>(<scope>): <subject>

  <body>
  ```
  示例:
  - `feat(Resources): add new HTML, CSS, and JS files for test page`
  - `chore: remove unused static assets and HTML files`
  - `style: add missing newline at end of files`
  - `feat(JavascriptBridge): add WKWebViewJavascriptBridge for iOS-web communication`
- **作者信息**: Ledger Heath <laored@outlook.com>

## 领域上下文
- **WebView 桥接**: 支持 JavaScript 与 iOS 原生代码的双向通信
- **本地资源管理**: HTML/CSS/JS/图片等静态资源打包在应用 Bundle 中
- **自定义协议**: 使用 QuantumLink:// 协议标识符访问本地资源
- **资源加载**: 支持多种文件类型 (HTML, JS, CSS, 图片, 字体等)
- **加载进度显示**: 使用 UIProgressView 显示网页加载进度
- **CORS 支持**: 允许跨域资源访问

## 重要约束
- **系统要求**: iOS 11.0 及以上版本(WKURLSchemeHandler 限制)
- **资源限制**: 本地资源必须包含在应用 Bundle 中才能正确加载
- **路径引用**: HTML 中的相对路径必须正确引用其他资源(CSS, JS, 图片等)
- **协议注册**: 自定义协议名称必须在所有代码中保持一致
- **性能考虑**: 大文件加载可能会影响用户体验

## 外部依赖
- **WebKit 框架**: Apple 官方框架,用于 WebView 功能
- **WKWebViewJavascriptBridge**: 第三方库,用于 JavaScript 和 Objective-C 之间的消息传递
  - 注册原生处理器供 JavaScript 调用
  - 调用 JavaScript 处理器并接收回调
  - 支持参数和返回值的 JSON 序列化
