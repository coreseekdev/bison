/* 经典计算器（bison 手册 calc 的直系变体）——C 参考版。
 * 与 calc-rs.y 结构逐规则对应；差异仅限：
 *   - %union(C) vs %define api.value.type(Rust 镜像类型)
 *   - 动作 C 语法 vs Rust 语法（对照"翻译落在 .y"的适配纪律）
 * 用途：examples/rust-calc/run.sh 里与 Rust 版对拍
 * （accept/reject、求值、verbose 错误消息、error 恢复）。
 */
%define parse.error verbose
%locations

%code {
#include <stdio.h>
#include <stdlib.h>

int yylex (void);
void yyerror (char const *msg);
}

%union { long num; }

%start input
%token <num> NUM
%type <num> exp
%left '+' '-'
%left '*' '/'
%precedence NEG

%%

input:
  %empty
| input line
;

line:
  '\n'
| exp '\n'  { printf ("%ld\n", $1); }
;

exp:
  NUM
| exp '+' exp        { $$ = $1 + $3; }
| exp '-' exp        { $$ = $1 - $3; }
| exp '*' exp        { $$ = $1 * $3; }
| exp '/' exp        { $$ = $1 / $3; }
| '-' exp %prec NEG  { $$ = -$2; }
| '(' exp ')'
;

%%

/* 手写词法器：整数、+ - * / ( )、换行；空格跳过；位置=字节偏移。 */
int
yylex (void)
{
  int c = getchar ();
  while (c == ' ' || c == '\t')
    {
      c = getchar ();
    }
  switch (c)
    {
    case EOF: return YYEOF;
    case '+': case '-': case '*': case '/': case '(': case ')': case '\n':
      return c;
    default:
      if ('0' <= c && c <= '9')
        {
          long v = 0;
          while ('0' <= c && c <= '9')
            {
              v = v * 10 + (c - '0');
              c = getchar ();
            }
          if (c != EOF)
            ungetc (c, stdin);
          yylval.num = v;
          return NUM;
        }
      return c; /* 未知字符 -> 语法错误 */
    }
}

void
yyerror (char const *msg)
{
  printf ("%s\n", msg);
}

int
main (void)
{
  return yyparse ();
}
