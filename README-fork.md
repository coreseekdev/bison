# coreseekdev/bison fork：Rust skeleton（feat/lalr1-rust）

上游：GNU Bison 3.8.2（v3.8.2 tag，最新 stable；GitHub 镜像 akimd/bison 已停更于
2022-10，fork master 保留其开发提交，skeleton 工作基于 v3.8.2）。

## 定位

为 bison 系 parser（PostgreSQL gram.y、goyacc 系 vitess MySQL 等）提供 **Rust 输出
skeleton**：`lalr1.rust` 以 `yacc.c` 为蓝本 1:1 移植，每段 Rust 代码旁保留对应 C
原文注释（含 yacc.c 行号），供逐行审计。服务 dendro-parse 的 PG P1 / MySQL P2
换装路线（见 [dendro-parse docs/PROGRESS.md] 的机制调研节）。

新增文件（全部 data 层，免构建即可用）：

| 文件 | 角色 |
|---|---|
| `data/skeletons/rust.m4` | Rust 语言宏（表格发射/值域窄化/token 常量/动作取值宏） |
| `data/skeletons/rust-skel.m4` | 分发（GLR/nondeterministic 响亮拒绝） |
| `data/skeletons/lalr1.rust` | 骨架本体（YyLoc/token 常量/九表/yyparse 全移植） |
| `examples/rust-calc/` | C/Rust 双跑对拍 harness（run.sh 一键验证） |

集成（`-L rust` 需要**构建后的 fork bison**；v0 未构建，用 `-S` 驱动）：
`src/getargs.c` valid_languages 加 `{ "rust", "rust-skel.m4", ".rs", ".rs", false }`、
`src/getargs.h` 字段宽度自适应、`data/local.mk` 注册三件套（Experimental 同 D 先例）。

## 用法（免构建开发回路）

```bash
# rust.m4 需在 bison 的 skeletonsdir（供 m4_include 解析）；开发机：
sudo cp data/skeletons/rust.m4 /usr/share/bison/skeletons/   # 或软链
# 生成（-S 用仓库内骨架全路径）：
bison -S data/skeletons/lalr1.rust -o parser.rs parser.y
# 一键端到端验证（生成/构建 C+Rust/表一致性/stdout 对拍）：
examples/rust-calc/run.sh
```

## 契约（适配 gram.y 时）

1. **语义值**：`%define api.value.type {Type}` **必填**（未设 b4_fatal），删除
   `%union`，以 `%code top` 提供手写 Rust 镜像类型（须 `Clone + Default`）。
   `%type <tag>` 标签可原样保留（与 api.value.type 共存，惰性文档）；带标签的
   `$n`/`$$` 展开为镜像字段投影（`$1` → `yyframe[n-1].tag`，`$$` → `yyval.tag`），
   与 C union 语义一致。
2. **动作**：保持 `$1/$$/$@` 语法；`$n` 为所有权取值（**每个引用一次**，重复引用
   先 `let v = $1.clone()`）。控制流直接写 `yyerrok();`/`yyclearin();`/
   `YYRECOVERING()`/`YYACCEPT();`/`YYABORT();`/`YYERROR();`/`YYNOMEM();`（骨架注入
   的 Cell+闭包同名实现，语义对照 yacc.c:745-772）。**YYBACKUP 不支持**（运行期
   panic；PG 不用）。
3. **词法器**：实现 `YyLexer` trait：`fn lex(&mut self, lval: &mut Type,
   lloc: &mut YyLoc) -> i32`（pure 形态，对应 PG `yylex(&yylval, &yylloc, scanner)`）。
   返回值：`YYEOF`(0)/负 = 输入结束；`YYerror`(256) = 词法器已报错，直入恢复；
   具名 token 用生成的 `pub const`；单字符 token 直接返回 ASCII 码。
   **`%lex-param` 不透传**——Lexer 实现自持其参数。`%parse-param` 透传为 yyparse
   额外实参（动作内可见）。
4. **错误**：回调 `yyerror: &mut dyn FnMut(&YyLoc, &str)`；`parse.error` 支持
   simple/verbose（PG 用 verbose）；custom/detailed 响亮拒绝。
5. **入口**：`pub fn yyparse<L: YyLexer>(lexer, yyerror[, parse_params]) -> i32`
   （0=接受，1=YYABORT，2=内存耗尽）。

## 偏差账（相对 yacc.c，全部有意且记录）

| 项 | C | Rust v0 | 影响 |
|---|---|---|---|
| 栈 | 固定数组+指针+RELOCATE/yyoverflow | Vec 自动增长 | YYINITDEPTH=初始容量，YYMAXDEPTH=上限（溢出报 "memory exhausted"） |
| 空规则默认值 | `yyval = yyvsp[1]`（未定义值，undocumented） | `Default::default()` | 空规则无动作时行为更干净 |
| %destructor | yydestruct 四位点显式调用 | 值出栈即 Drop | 无 %destructor 语法下不可观察（v0 拒绝 %destructor） |
| yydebug/trace | 宏族 + %printer | 不发射 | v0 无 trace；%printer 拒绝 |
| 动作控制流 | C 预处理器宏（立即 goto） | Cell+闭包（动作后统一派发） | 动作文本被 output.c 嵌套引号保护，m4 宏不可展开；派发语义与立即 goto 等价 |
| push parser / LAC / GLR | 支持 | 拒绝（complain） | PG/vitess 不用 |

## 验证账（examples/rust-calc/run.sh 一键复跑）

1. **表一致性**：同一 .y 经 stock `yacc.c` 与 `lalr1.rust`，九表+translate 逐值
   相等（toy 21 状态；**PG gram.y 适配版 6223 状态/115489 项/3286 规则全绿**）。
2. **运行一致性**：calc 与 calc-err（error 恢复变体）双语料，C vs Rust stdout
   逐字节一致 + 返回码一致——覆盖求值、优先级、verbose 期望集文案（含
   `yyargn-1` 容量语义：>4 期望丢列表保留意外 token）、error 恢复流、yyerrok、
   C 经典默认 `$$=$1` 语义（yylval 拷贝）。
3. 生成物 rustc 编译零警告（edition 2021）。

## 已知边界（实现备忘）

- 动作文本文档注释中出现形如 `b4_xxx` 的词会触发 scan-skel 的
  "suspicious sequence" 警告（无害）；骨架字面 `[ ]` 必须写 `@{`/`@}`（scan-skel
  转义），`@` 本身是保留字符（`@@` 才是字面 @）。
- `%code top/requires` 发射在文件头，`%code provides` 与 epilogue（`%%` 后原文）
  发射在 yyparse 之后——Rust 适配的辅助类型（镜像 struct）放 `%code top`。
- 规则号→产生式文本元数据（RULE_TEXT）：bison m4 层无现成数据，动作臂注释
  `// lhs: rhs` 已携带；独立元数据表列 v1。

## 后续路线

1. **PG 适配**（dendro-parse P1 换装）：vendored gram.y 删 %union→api.value.type
   （43 标签保留）、去 %name-prefix、C prologue/动作按规则族分批手译（每批一
   提交、golden 驱动），逐规则响亮 Unsupported。
2. **vitess sql.y**（P2 评估）：goyacc 语法需预处理（Go 语法 %union、定制
   `%struct` 扩展），再走同一路线。
3. v1 候选：%destructor、%printer、trace、RULE_TEXT 元数据表、bison testsuite
   （tests/rust.at）、bison 构建系统打通（autotools/gnulib）后验证 `-L rust`。
