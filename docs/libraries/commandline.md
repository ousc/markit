# commandline · 命令与终端交互

如果要让用户输入子命令和选项，并在长任务期间看到进度，可以从下面的 hello 命令开始。Markit 的[构建终端](../showcase/terminal.md)展示了进度行和最终结果的区别。

## 接入示例


`commandline` 是宏驱动的仓颉 CLI 框架，用少量注解定义命令、选项、帮助文本和终端交互。

```cangjie
import commandline.macros.{CLIApp, Cmd, Opt, Plain}
import commandline.terminal.progressLogger

@CLIApp[name: "myapp", version: "1.0.0", description: "My CLI tool"]
class MyApp {}

@Cmd[command: ["hello"], description: "Say hello"]
class HelloCommand {
    @Opt[["--name", "-n"], help: "Your name", required: true]
    public var name: ?String = None

    public func execute(): Int {
        @Plain("Hello, ${name.getOrThrow()}!")
        return 0
    }
}

main(args: Array<String>): Int {
    return MyApp(args).use(HelloCommand()).execute()
}
```

它提供：

- `@CLIApp`、`@Cmd`、`@Opt` 命令定义宏。
- `@Success`、`@Warn`、`@Err`、`@Info`、`@Plain` 等输出宏。
- spinner、progress、颜色、confirm、prompt、select、multi-select 等终端能力。
- 自动帮助文本、未知命令提示和必填参数校验。

## 继续阅读

[查看源码](https://gitcode.com/Cangjie-TPC/markit/tree/main/commandline) · [选择其他库](project-map.md)
