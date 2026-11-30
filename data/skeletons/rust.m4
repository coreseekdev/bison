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
# A Rust `pub const` for each *named* visible token, except:
#  - the pseudo-symbols 0/1/2 (EOF / error / undef) — their codes are
#    protocol constants documented on YyLexer (0 = EOF; 1 = error);
#  - single-character tokens (id like '(') — their external code is the
#    ASCII value, returned directly by the lexer.
m4_define([b4_token_enum],
[m4_if(m4_eval($1 > 2), 1,
  [b4_token_visible_if([$1],
    [m4_bmatch(b4_symbol([$1], [id]), [^'.*'$], [],
      [m4_format([[/// Token %s, to be returned by the scanner.
pub const %s: i32 = %s;
]],
                 b4_symbol([$1], [tag]),
                 b4_symbol([$1], [id]),
                 b4_symbol([$1], b4_api_token_raw_if([[number]], [[code]])))])])])])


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
# The value frame (yyframe) was taken off the stack before the action ran;
# yy_rhs() moves the slot out (leaving Default behind).
m4_define([b4_rhs_data],
[yy_rhs($2)])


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
[yy_floc($2)])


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
m4_define([b4_parse_param_decl],
[m4_ifset([b4_parse_param],
          [b4_remove_comma([$1],
                           b4_param_decls(b4_parse_param))],
          [$1])])

m4_define([b4_param_decls],
          [m4_map([b4_param_decl], [$@])])
m4_define([b4_param_decl], [, $1])

m4_define([b4_remove_comma], [m4_ifval(m4_quote($1), [$1, ], [])m4_shift2($@)])


## ------------------------ ##
## Control flow in actions. ##
## ------------------------ ##

# User actions are emitted inline inside yyparse's state-machine loop
# (labelled 'yystate_machine), so control-flow tokens expand to plain Rust
# statements — no macro-hygiene involved.  m4 expands these tokens inside
# unquoted action text; a bare occurrence inside a comment/string may be
# rewritten — adapted grammars should avoid that (README-fork.md).

# YYACCEPT/YYABORT/YYNOMEM leave the loop; the epilogue after the loop is
# yyreturnlab (cleanup + return yyresult), mirroring yacc.c's gotos.
m4_define([YYACCEPT],  [{ yyresult = 0; break 'yystate_machine; }])
m4_define([YYABORT],   [{ yyresult = 1; break 'yystate_machine; }])
m4_define([YYNOMEM],   [{ yyresult = 2; break 'yystate_machine; }])
# YYERROR joins the recovery path (yyerrorlab).
m4_define([YYERROR],   [{ yylabel = Label::YYErrorLab; continue 'yystate_machine; }])
m4_define([YYRECOVERING], [(yyerrstatus != 0)])
m4_define([yyclearin], [{ yychar = YYEMPTY; }])
m4_define([yyerrok],   [{ yyerrstatus = 0; }])
# v0: loud failure — report at rustc time.
m4_define([YYBACKUP],  [{ ::std::compile_error!("YYBACKUP is not supported by the Rust skeleton (v0)"); }])
