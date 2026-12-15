<p align="center">
  <img src="https://img.shields.io/badge/Cangjie-SeaJson-ff6b35?style=for-the-badge&labelColor=1a1a2e" alt="SeaJson" />
  <img src="https://img.shields.io/badge/version-1.5.0-blue?style=for-the-badge&labelColor=1a1a2e" alt="Version" />
  <img src="https://img.shields.io/badge/license-Apache%202.0-green?style=for-the-badge&labelColor=1a1a2e" alt="License" />
</p>

<div align="center">
<span style="font-weight:300;font-size:38px">SeaJson / 释笺</span><br/>
<span style="font-weight:100;font-size:26px">一套集解析、写入、校验与查询于一体的完整 JSON 解决方案</span>
<p align="center">
  <strong>零 stdx 依赖，集解析、写入、校验与查询于一体的纯仓颉 JSON库</strong><br>
  <sub>流式写入 · 零拷贝视图 · FastValue · 缓冲区池化 · JSONPath · Schema</sub>
</p>
</div>
<p align="center">
  <a href="https://github.com/Celading/SeaJson">开源主仓</a> ·
  <a href="https://pkg.cangjie-lang.cn/package/SeaJson">中心仓</a>
</p>

> 当前文档对应版本：`1.5.0`

## 什么是释笺

SeaJson（释笺）是一个面向云原生场景的纯仓颉 JSON 处理库，以“强类型契约 + 零拷贝视图解析 + 缓冲区池化”为核心，提供 JSON 序列化与反序列化能力。定义名是 `SeaJson 释笺` ，但是你想称作 释笺`fromJson` 、 笺释`toJson` 随你所想🤔。


## 特性

- 核心功能**零 stdx 依赖**
- 默认遵循 **RFC 8259** 规范；可通过特性开关启用宽松模式
- **流式写入器**，避免中间对象分配
- **JSONPath 查询**，方便导航复杂结构
- **JSON Schema 校验**（Draft-07 子集）
- **详细的错误报告**，包含 JSON 路径与位置
- 完整 **Unicode 支持**，包括代理对和非 ASCII 转义
- **后端无关的契约**（`JsonEncodable`、`JsonDecodable`）
- **性能优化**：
  - 通过 `StringPool` 实现字符串驻留，键名存储更省内存
  - 通过 `JsonBufferPool` 实现缓冲区池化，降低 GC 压力
  - 小整数解析（0-99）快速路径
  - 通过 `DiagnosticStrategy` 支持诊断策略切换（默认 `FullDiagnostics`，可选用 `LightDiagnostics` 以较少错误细节换取更高吞吐）
  - `parseJsonView` 提供安全的零拷贝视图解析路径
  - `parseJsonFast` / `parseJsonFastValue` 提供独立 fast lane，用于严格校验、延迟物化和 ASCII key 快速访问实验

## 快速开始

### 安装

在 `cjpm.toml` 中添加：

```toml
[dependencies]
  seajson = { git = "git@github.com:Celading/SeaJson.git" }
```

### 解析 JSON

```cangjie
import seajson.*

let json = "{\"name\":\"Alice\",\"age\":30}"
let value = parseJson(json)

// 提取字段
let name = jsonFieldString(value, "name")  // Some("Alice")
let age = jsonFieldInt(value, "age")        // Some(30)

// 带默认值
let name = jsonFieldStringOr(value, "name", "unknown")
let age = jsonFieldIntOr(value, "age", 0)
```

### 构建 JSON（流式写入器）

```cangjie
import seajson.*

let output = buildJsonObject { w =>
    w.name("id").value(42)
    w.name("label").value("hello")
    w.name("active").value(true)
}
// {"id":42,"label":"hello","active":true}
```

### JSONPath 查询

```cangjie
import seajson.*

let json = """
{
    "store": {
        "book": [
            {"title": "Book 1", "price": 10},
            {"title": "Book 2", "price": 20}
        ]
    }
}
"""

let v = parseJson(json)

// 获取第一本书的标题
let title = jsonPathOne(v, "$.store.book[0].title")  // Some("Book 1")

// 负数数组下标
let lastBook = jsonPathOne(v, "$.store.book[-1]")    // 最后一本书

// 数组切片
let firstTwo = jsonPathOne(v, "$.store.book[0:2]")   // 前两本书

// 递归下降 —— 查找任意深度的所有 title
let allTitles = jsonPathAll(v, "$..title")
```

### Fast Lane 解析

```cangjie
import seajson.*

let result = parseJsonFast("{\"ok\":true,\"count\":42}")
println(result.valueCount)

let fast = parseJsonFastValue("{\"name\":\"SeaJson\",\"count\":42}")
match (jsonFastFieldAscii(fast, "count")) {
    case Some(v) =>
        match (jsonFastAsInt(v)) {
            case Some(n) => println(n)
            case None => println("count is not an integer")
        }
    case None => println("missing count")
}
```

### JSON Schema 校验

```cangjie
import seajson.*

let schema = parseJson("""
{
    "type": "object",
    "required": ["name"],
    "properties": {
        "name": {"type": "string", "minLength": 1},
        "age": {"type": "integer", "minimum": 0},
        "email": {"type": "string"}
    }
}
""")

let validData = parseJson("{\"name\":\"Alice\",\"age\":30}")

// 快速检查
if (isValidSchema(validData, schema)) {
    println("校验通过！")
}

// 详细错误信息
match (validateSchema(validData, schema)) {
    case Valid => println("校验通过！")
    case Invalid(errors) =>
        for (e in errors) {
            println("${e.path}: ${e.message}")
        }
}
```

### 特性开关

```cangjie
import std.collection.ArrayList

// 读取特性
let features = ArrayList<JsonReadFeature>()
features.add(AllowTrailingComma)  // 允许尾随逗号，如 [1,2,]
features.add(AllowComments)       // 允许 // 和 /* */ 注释
features.add(AllowSingleQuotes)   // 允许使用单引号表示字符串

let v = parseJson(json, features: features)

// 写入特性
let writeFeatures = ArrayList<JsonWriteFeature>()
writeFeatures.add(PrettyPrint)    // 格式化缩进输出
writeFeatures.add(EscapeNonAscii) // 将非 ASCII 字符转义为 \uXXXX
writeFeatures.add(WriteNulls)     // 输出值为 null 的字段
```

### 错误处理

```cangjie
// 使用 Option 安全解析
match (tryParseJson(input)) {
    case Some(v) => process(v)
    case None => println("无效的 JSON")
}

// 获取详细错误信息
try {
    let v = parseJson(input)
} catch (e: JsonDecodeError) {
    println("${e.kindName} 位于 ${e.path}: ${e.message}")
}
```

## API 参考

| 文件 | 描述 |
|------|------|
| `seajson.cj` | 版本信息、包文档 |
| `native_reader.cj` | `JsonReader`、`parseJson`、`tryParseJson`、`parseJsonView`、`tryParseJsonView` |
| `json_fast_reader.cj` | `JsonFastReader`、`JsonFastValueReader`、`parseJsonFast`、`parseJsonFastValue` |
| `native_writer.cj` | `JsonWriter`、`buildJsonObject`、`buildJsonArray` |
| `json_value.cj` | `JsonValue` 枚举、查询辅助函数、类型转换 |
| `json_value_view.cj` | `JsonValueView` 零拷贝视图 |
| `json_read_options.cj` | `JsonReadOptions`、`DiagnosticStrategy`（`FullDiagnostics` / `LightDiagnostics`） |
| `json_object_index.cj` | `JsonObjectIndex`、`objectIndexMinFields` 阈值 |
| `json_path.cj` | `JsonPath`、`jsonPathOne`、`jsonPathAll` |
| `json_schema.cj` | `validateSchema`、`isValidSchema`、`SchemaError` |
| `json_text.cj` | 底层字符串转义工具 |
| `json_builder.cj` | 简易字段/记录构建器 |
| `json_decode_error.cj` | `JsonDecodeError`、`JsonErrorKind` |
| `json_feature.cj` | `JsonWriteFeature`、`JsonReadFeature` |
| `contract.cj` | `JsonEncodable`、`JsonDecodable` 接口 |
| `string_pool.cj` | 字符串驻留的 `StringPool`、`defaultStringPool` |
| `json_buffer_pool.cj` | 内存复用的 `JsonBufferPool`、`defaultBufferPool` |

## 设计原则

1. 核心功能**零 stdx 依赖**
2. 默认遵循 **RFC 8259** 规范
3. **流式写入器**避免中间对象分配
4. **错误信息**包含路径与位置
5. **特性开关**借鉴 Jackson 设计模式
6. 提供 **JSONPath** 灵活查询
7. 内置 **Schema 校验**保障数据完整性

## 运行要求

- Cangjie SDK 1.1.0 或更高版本

## 支持平台

| 系统 / 平台 | 架构 / 机型线 | 状态 | 说明 |
|:---|:---|:---:|:---|
| macOS | aarch64 (Apple Silicon) | ✅ | 默认开发主线之一 |
| macOS | x86_64 (Intel) | ✅ | 已覆盖 |
| Linux | x86_64/aarch64 | ✅ | 通用 GNU/Linux |
| EulerOS | Taishan/x86_64 | ✅ | 与通用 Linux |
| Windows | x86_64 | ✅ | 默认 Windows 兼容线 |
| OpenHarmony | aarch64/x86_64 | ✅ | OHOS 公开适配线 |
| HarmonyOS | arm64 | ✅ | 终端 / 设备侧部署线 |
| LoongArch | LoongArch64 | 规划中 | 后续平台扩展预留 |

## 许可证

Apache License 2.0

## 致谢

设计受以下项目影响：
- [FastJson2](https://github.com/alibaba/fastjson2) —— 性能优化模式
- [Jackson](https://github.com/FasterXML/jackson) —— 特性开关设计
- [JSONPath](https://goessner.net/articles/JsonPath/) —— 查询语法
- [JSON Schema](https://json-schema.org/) —— 校验规范
