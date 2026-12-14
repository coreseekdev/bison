                                                            -*- Autoconf -*-

# Rust language support for Bison (coreseekdev fork).
# Part of the Rust skeleton: data/skeletons/lalr1.rust.
# Conventions follow java.m4/d.m4; Rust code emitted via @{ @} escapes
# for literal brackets (scan-skel.l converts them after m4).

# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

m4_include(b4_skeletonsdir/[c-like.m4])
SRCRUSTM4V9



## ------------ ##
## Data types.  ##
## ------------ ##

# b4_int_type(MIN, MAX)
# ---------------------
# The smallest Rust integer type able to hold [MIN, MAX].
m4_define([b4_int_type],
[m4_if(b4_ints_in($@,   [-128],   [127]), [1], [i8],
       b4_ints_in($@, [-32768], [32767]), [1], [i16],
                                               [i32])])

# b4_int_type_for(NAME)
# ---------------------
m4_define([b4_int_type_for],
[b4_int_type($1_min, $1_max)])

# b4_null
# -------
# C/Java terminate their name tables with a null sentinel (output.c
# appends " ]b4_null[" to tname/names data).  Rust slices need no
# sentinel: expand to nothing (the trailing comma is legal in Rust).
m4_define([b4_null], [])


# b4_typed_parser_table_define(TYPE, NAME, DATA, COMMENT)
# -------------------------------------------------------
# Emit:
#   pub static YY<NAME-UPPERCASED>: &[TYPE] = &[ DATA ];
# $3 (DATA) sits OUTSIDE quoted strings so the muscle macro (b4_pact etc.)
# expands; $1/$2 substitute textually inside the string (already literal).
# Literal Rust brackets are emitted via scan-skel escapes @{ and @}.
m4_define([b4_typed_parser_table_define],
[m4_ifval([$4], [b4_comment([$4])
])dnl
[pub static YY]m4_translit([$2], [a-z], [A-Z])[: &@{$1@} = &@{]dnl
$3 dnl
[@};
]])


# b4_integral_parser_table_define(NAME, DATA, COMMENT)
#-----------------------------------------------------
m4_define([b4_integral_parser_table_define],
[b4_typed_parser_table_define(b4_int_type_for([$2]), [$1], [$2], [$3])])


## ------------- ##
## Token kinds.  ##
## ------------- ##


# b4_token_enum(TOKEN-NUM)
# ------------------------
# A Rust `pub const` for each visible token, including the three
# protocol pseudo-symbols (YYEOF/YYerror/YYUNDEF — codes the scanner
# may return, see the YyLexer docs).  Single-character tokens (id
# like '(') are ASCII literals; no const is emitted for them.
# Definitions use raw identifiers (r#NAME): goyacc-style grammars
# (TiDB) name tokens in lowercase, some of which collide with Rust
# keywords (as/if/in/...).  Raw syntax is a no-op for non-keyword
# names, and keyword-named tokens are referenced as r#NAME at use
# sites.  (r#crate/r#self/r#Self/r#super remain illegal — complain
# loudly if a grammar ever declares them.)
m4_define([b4_token_enum],
[b4_token_visible_if([$1],
  [m4_bmatch(b4_symbol([$1], [id]), [^'.*'$], [],
    [m4_if(b4_symbol([$1], [id]), [crate], [],
           b4_symbol([$1], [id]), [self], [],
           b4_symbol([$1], [id]), [Self], [],
           b4_symbol([$1], [id]), [super], [],
    [m4_format([[/// Token %s, to be returned by the scanner.
#[allow(non_upper_case_globals)]
pub const r#%s: i32 = %s;
]],
               b4_symbol([$1], [tag]),
               b4_symbol([$1], [id]),
               b4_symbol([$1], b4_api_token_raw_if([[number]], [[code]])))])])

    /* raw-illegal 四名（crate/self/Self/super）：改用 <id>_ 后缀形态并显
       式注释改名（使用侧按常量名检索即可）。 */
    m4_format([[/// Token %s (renamed: raw-illegal "%s" -> "%s_").
#[allow(non_upper_case_globals)]
pub const %s_: i32 = %s;
]],
              b4_symbol([$1], [tag]),
              b4_symbol([$1], [id]),
              b4_symbol([$1], [id]),
              b4_symbol([$1], [id]),
              b4_symbol([$1], b4_api_token_raw_if([[number]], [[code]])))])])])


# b4_token_enums
# --------------
m4_define([b4_token_enums],
[b4_any_token_visible_if([// Token kinds.
b4_symbol_foreach([b4_token_enum])])])


## -------- ##
## Checks.  ##
## -------- ##

b4_percent_define_check_kind([[api.value.type]], [code], [deprecated])


## ---------------- ##
## Default values.  ##
## ---------------- ##

# b4_yystype
# ----------
# The semantic value type.  REQUIRED: unlike java (Object default), the Rust
# skeleton refuses to guess — the grammar must %define api.value.type {Name}.
# The type must implement Clone + Default (enforced by rustc).
m4_define([b4_yystype], [b4_percent_define_get([[api.value.type]])])

# Location type (v0): skeleton-owned byte-offset span.
# api.location.type support is deferred (complained about in lalr1.rust).
m4_define([b4_location_type], [YyLoc])


## ----------------- ##
## Semantic Values.  ##
## ----------------- ##


# b4_symbol_value(VAL, [SYMBOL-NUM], [TYPE-TAG])
# ----------------------------------------------
# C semantics: a tagged value is the union member of the same name.
# Rust semantics: the api.value.type mirror struct has a field of the same
# name, so the tagged access is a (partial-move) field projection.
# Each $n reference may be consumed once — repeated uses must bind first
# (e.g. `let s = yy_rhs(1).clone();`).  See README-fork.md.
m4_define([b4_symbol_value],
[m4_ifval([$3],
          [($1).$3],
          [m4_ifval([$2],
                    [b4_symbol_if([$2], [has_type],
                                  [($1).b4_symbol([$2], [type])],
                                  [$1])],
                    [$1])])])


# b4_lhs_value([SYMBOL-NUM], [TYPE])
# ----------------------------------
# Expansion of $$.  yyval is a mutable local in yyparse.
m4_define([b4_lhs_value],
[b4_symbol_value([yyval], [$1], [$2])])


# b4_rhs_data(RULE-LENGTH, POS)
# -----------------------------
# Position POS (1-based) of a rule whose RHS has RULE-LENGTH symbols.
# Expands INLINE to a take of the frame slot (leaving Default behind):
# adapted grammars keep writing $1/$3 like C; each reference consumes once.
m4_define([b4_rhs_data],
[::std::mem::take(&mut yyframe@{($2) - 1@})])


# b4_rhs_value(RULE-LENGTH, POS, SYMBOL-NUM, [TYPE])
# --------------------------------------------------
m4_define([b4_rhs_value],
[b4_symbol_value([b4_rhs_data([$1], [$2])], [$3], [$4])])


# b4_lhs_location()
# -----------------
# Expansion of @$.
m4_define([b4_lhs_location],
[(yyloc)])


# b4_rhs_location(RULE-LENGTH, POS)
# ---------------------------------
# Expansion of @POS.  Locations live in the parallel frame; YyLoc is Copy.
m4_define([b4_rhs_location],
[yyflocs@{($2) - 1@}])


# b4_lex_param
# b4_parse_param
# --------------
# If defined, b4_lex_param arrives double quoted, but below we prefer
# it to be single quoted.  Same for b4_parse_param.

# TODO: should be in bison.m4
m4_define_default([b4_lex_param], [[]])
m4_define([b4_lex_param], b4_lex_param)
m4_define([b4_parse_param], b4_parse_param)

# b4_parse_param_decl
# -------------------
# Extra formal arguments of yyparse (Rust style: `name: Type`).
# %lex-param is NOT forwarded: the YyLexer implementation owns its own
# parameters (v0 contract; see README-fork.md).
# PA9 修正：改为 m4_map 直连（逐「对」应用 b4_param_decl，$1 = 声明文本），
# 不再经 b4_remove_comma 的空实参移位——旧形态对 %parse-param 值文本的
# 引号层级敏感（首个形参前导逗号缺失缺陷，消费方被迫用前导逗号规避）。
# PA9 起消费方语法已去掉前导逗号规避（见 dendro-parse adapted 语法）。
m4_define([b4_parse_param_decl],
[m4_ifset([b4_parse_param],
          [b4_param_decls(b4_parse_param)],
          [$1])])

m4_define([b4_param_decls],
          [m4_map([b4_param_decl], [$@])])
m4_define([b4_param_decl], [, $1])

m4_define([b4_remove_comma], [m4_ifval(m4_quote($1), [$1, ], [])m4_shift2($@)])



# b4_case(ID, CODE, [COMMENTS])
# -----------------------------
# 动作臂：N => { ... }，COMMENTS 为规则文本（LHS: RHS）注释。
# 动作文本由 scan-code 处理（$n 已转为取值宏调用），raw [ ] 在 Rust 侧合法。
# 注：output.c 给动作文本额外包了一层 [ ]（内嵌 b4_syncline）；m4_unquote
# 剥掉它，使动作文本中的控制流宏（YYERROR/yyclearin/yyerrok...）得以展开
# ——C 骨架靠 C 预处理器宏实现同一目的。
m4_define([b4_case],
[                $1 => {m4_ifval([$3], [ // $3])dnl
m4_unquote([$2])
                }])


# b4_predicate_case(LABEL, CONDITIONS)
# ------------------------------------
# 谓词规则：条件不成立 -> YYERROR（进恢复）。
# PA9：谓词规则不子函数化（条件失败需直跳 ErrorLab，且条件里的 $n 直接读
# yyparse 的帧），仍留在 yyparse 内联臂。
m4_define([b4_predicate_case],
[                $1 => {
                if !(m4_unquote([$2])) {
                    yylabel = Label::ErrorLab;
                    continue 'yystate_machine;
                }
                }])


## --------------------------- ##
## Action sub-functions (PA9). ##
## --------------------------- ##

# ARCH PA9「全力缩小 stack size」：每条含动作的规则发射一个模块级
# #[inline(never)] fn yyaction_N，yyparse 自身帧只含 LALR 栈机状态（常数
# 大小，不随动作数线性增长）；各动作的局部量/中间值活在各子函数的小帧里
# （与单条规则成正比）。动作文本（scan-code 展开后）逐字节原样内嵌，仅
# 发射外壳变化。同一份 b4_actions muscle 由 lalr1.rust 用 m4_pushdef 跑
# 两遍：b4_action_subfn_case 发射函数体，b4_action_call_case 发射调用臂。
# 控制流协议：YYACCEPT/YYABORT/YYERROR/YYNOMEM 由子函数内的同名闭包写入
# 局部 Ctl Cell，经返回值带回 yyparse 统一派发（与 v0 的动作后派发语义
# 等价）；yyerrok/yyclearin/YYRECOVERING 经转发进来的解析器状态 Cell 实现。

# b4_pair_decl([X]) / b4_pair_name([X]) / b4_pair_type([X])
# ---------------------------------------------------------
# %parse-param 「对」的 decl/name/type 分量。$1 = decl 分量纯文本（实参收集
# 已剥净引号壳；适配语法首参前导逗号写法时以「, 」开头，index=0 可判定）。
# name/type 用 substr/index 纯算术取冒号前后字段（逗号值形态也不会切割
# 实参——substitution 文本的逗号不改变本调用已定的实参边界）。
m4_define([b4_pair_decl],
[m4_if(m4_index([$1], [,]), [0],
       [m4_substr([$1], [2], m4_eval(m4_len([$1]) - 2))],
       [$1])])

m4_define([b4_pair_name],
[m4_if(m4_index([$1], [,]), [0],
       [m4_substr([$1], [2], m4_eval(m4_index([$1], [:]) - 2))],
       [m4_substr([$1], [0], m4_index([$1], [:]))])])

m4_define([b4_pair_type],
[m4_bpatsubst(m4_substr([$1], m4_eval(m4_index([$1], [:]) + 1),
              m4_eval(m4_len([$1]) - m4_index([$1], [:]) - 1)), [^ +], [])])


# b4_param_subfn_decl(PAIR)
# -------------------------
# 单个 %parse-param 元素 -> 子函数形参（自带 ", " 前缀）。PAIR 经 $1 转发
# 给 b4_pair_decl（$1 substitution 的文本逗号不切割已收集的实参边界）。
m4_define([b4_param_subfn_decl],
[m4_if([1], [1], [, ]b4_pair_decl($1))])


# b4_subfn_parse_param_decls
# --------------------------
# 全部 %parse-param 的子函数形参表（", a: T, b: U"；无 %parse-param 时空）。
# 调用约定同上游 b4_param_decls：以 (b4_parse_param) 为参——宏展开的
# [decl, type] 对随顶层逗号分裂为 $@，经 [$@] 重引号后 m4_map 逐「对」应用。
m4_define([b4_subfn_parse_param_decls],
[m4_map([b4_param_subfn_decl], [$@])])


# b4_param_subfn_arg(PAIR)
# ------------------------
# 单个 %parse-param 元素 -> 调用侧实参名（自带 ", " 前缀）。
m4_define([b4_param_subfn_arg],
[m4_if([1], [1], [, ]b4_pair_name($1))])


# b4_subfn_parse_param_args
# -------------------------
# 全部 %parse-param 的调用实参表（", a, b"；无 %parse-param 时空）。
# 约定同 b4_subfn_parse_param_decls（[$@] 重引号）。
m4_define([b4_subfn_parse_param_args],
[m4_map([b4_param_subfn_arg], [$@])])


# b4_param_subfn_type(PAIR)
# -------------------------
# 单个 %parse-param 元素 -> 仅类型（fn 指针类型形参表用；fn 类型不许带
# 形参名）。
m4_define([b4_param_subfn_type],
[m4_if([1], [1], [, ]b4_pair_type($1))])


# b4_subfn_parse_param_types
# --------------------------
# 全部 %parse-param 的仅类型表（供 YyActionFn fn 指针类型；无 %parse-param
# 时空）。约定同上（[$@] 重引号）。
m4_define([b4_subfn_parse_param_types],
[m4_map([b4_param_subfn_type], [$@])])


# b4_action_subfn_case(ID, CODE, [COMMENTS], PARAM-DECLS)
# -------------------------------------------------------
# 规则 N 的动作 -> 模块级独立函数（PA9）。CODE 原样内嵌（动作文本逐字节
# 不变）；前置段注入与 v0 yyparse Reduce 臂完全同构的上下文（yyval 默认
# 取首元素、yyloc 默认合并、控制流闭包），保证语义等价。
# PARAM-DECLS 由 lalr1.rust 的 pushdef 包装经 m4_dquote 作为第 4 参传入
# （含逗号的形参表不可在 rust.m4 装载期裸烘焙进 m4_define 实参流——顶层
# 逗号会切参数）。
# Rust 字面方括号一律写 @{ @}（scan-skel 终段转换，对 m4 惰性）；花括号
# 字面；b4_yystype 装载期烘焙（值型名无顶层逗号）；m4_ifval/m4_unquote
# 以 $N 为参，在块内惰性、展开期求值。
# 签名对照 yacc.c 动作可见上下文：
#   yyframe/yyflocs      — RHS 值/位置帧（$N = mem::take 所有权语义不变）
#   yyloc_in             — YYLLOC_DEFAULT 合并后的 @@$ 初值（经 yyloc 读改带回）
#   yyerrstatus/yychar   — yyerrok/yyclearin/YYRECOVERING 所需解析器状态
#   yyerror + %parse-param — 动作可见外部上下文，逐参转发
#   返回 (yyval, yyloc, Ctl)
m4_define([b4_action_subfn_case],
[m4_ifval([$3], [// $3
])dnl
#@{inline(never)@}
#@{allow(unused_variables, unused_mut, unused_assignments, unused_parens, unused_braces, non_snake_case)@}
fn yyaction_$1(mut yyframe: &mut @{]b4_yystype[@}, mut yyflocs: &mut @{YyLoc@}, yyloc_in: YyLoc,
               yyerrstatus: &::std::cell::Cell<i32>, yychar: &::std::cell::Cell<i32>,
               yyerror: &mut dyn FnMut(&YyLoc, &str)$4) -> (]b4_yystype[, YyLoc, Ctl) {
    // C 1928：yyval = yyvsp@{1-yylen@}（默认取首元素；空帧干净取 Default，
    // 与 yacc.c 读未定义栈顶的 undocumented 差异见 README-fork.md 偏差账）。
    let mut yyval: ]b4_yystype[ = if !yyframe.is_empty() { yyframe@{0@}.clone() } else { Default::default() };
    // C 1930-1933：YYLLOC_DEFAULT 默认合并已由调用方算好传入；@@$（yyloc）
    // 的读改经返回值带回。
    let mut yyloc: YyLoc = yyloc_in;
    // 动作内控制流接口（对照 C 预处理器宏；Cell 共享可变性）。
    // C 原文：yyerrok=yyerrstatus=0(745)；yyclearin=yychar=empty(746)；
    //   YYRECOVERING=!!yyerrstatus(754)；YYACCEPT(748)/YYABORT(749)/
    //   YYERROR(750->yyerrorlab)/YYNOMEM(751)。YYBACKUP v0 不支持。
    let yyctl = ::std::cell::Cell::new(Ctl::None);
    #@{allow(non_snake_case)@}
    let yyerrok = || yyerrstatus.set(0);
    #@{allow(non_snake_case)@}
    let yyclearin = || yychar.set(YYEMPTY);
    #@{allow(non_snake_case)@}
    let YYRECOVERING = || yyerrstatus.get() != 0;
    #@{allow(non_snake_case)@}
    let YYACCEPT = || yyctl.set(Ctl::Accept);
    #@{allow(non_snake_case)@}
    let YYABORT = || yyctl.set(Ctl::Abort);
    #@{allow(non_snake_case)@}
    let YYERROR = || yyctl.set(Ctl::Error);
    #@{allow(non_snake_case)@}
    let YYNOMEM = || yyctl.set(Ctl::NoMem);
    #@{allow(non_snake_case)@}
    let YYBACKUP = || {
        panic!("YYBACKUP is not supported by the Rust skeleton (v0)")
    };
m4_unquote([$2])
    (yyval, yyloc, yyctl.get())
}
])


# b4_action_call_case(ID, COMMENTS)
# ---------------------------------
# yyparse 内 match yyrule 的分派臂（PA9）：动作文本（CODE）不在此展开（函数
# 体在 b4_action_subfn_case），臂只产 fn 指针（统一 YyActionFn 类型，见
# lalr1.rust match 前的定义）；统一调用+回写在 match 之后单点完成。
# 每臂一个 let 会令 debug 构建的 yyparse 帧随臂数线性膨胀（2,255 臂 × 每臂
# 值元组槽位 ≈ 6 MiB——正是本工程要消灭的形态），故必须单点化。
m4_define([b4_action_call_case],
[                $1 => Some(yyaction_$1 as YyActionFn),m4_ifval([$2], [ // $2])dnl])

## ------------------------ ##
## Control flow in actions. ##
## ------------------------ ##

# 对照 C 的预处理器宏（YYACCEPT/YYABORT/YYERROR/YYNOMEM/yyerrok/yyclearin/
# YYRECOVERING/YYBACKUP）。动作文本被 output.c 的嵌套引号保护，m4 宏在
# 其中不展开（C 骨架靠 C 预处理器宏，Rust 侧由 lalr1.rust 注入 Cell+闭包
# 同名实现：动作里直接写 yyerrok(); / YYERROR(); 等，语义与 C 一致）。
# YYBACKUP v0 不支持（PG 不用）——见 lalr1.rust 的闭包区注释。
