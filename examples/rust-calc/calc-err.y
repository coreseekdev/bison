/* 计算器·错误恢复变体（C 参考版）——与 calc.y 差异：
 *   line 增加 `error '\n' { yyerrok; }` 规则，驱动 yyerrlab1 的
 *   pop-to-shift-error + 恢复后继续 + yyerrok 三 token 规则重置。
 * 与 calc-err-rs.y 逐规则对应。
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
| exp '\n'      { printf ("%ld\n", $1); }
| error '\n'    { yyerrok; printf ("recovered\n"); }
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
    case EOF: return 0;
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
      return c;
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
