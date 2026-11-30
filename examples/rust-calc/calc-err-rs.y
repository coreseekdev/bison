// 计算器·错误恢复变体——Rust 骨架适配版（与 calc-err.y 逐规则对应）。
// 与 calc.y 逐规则对应；差异仅限（即 PG 适配模式的微缩）：
//   - %union 删除，改 %define api.value.type {i64}（消费者手写镜像类型）
//   - 动作保持 $1/$$ 语法（骨架展开为帧取值/yyval 成员访问）
//   - 词法器/main 以 epilogue 携带（bison 原样拷贝到生成文件尾部）
%define parse.error verbose
%locations
%code top {
// C %union { long num; } 的 Rust 镜像（消费者手写）。
#[derive(Clone, Default, Debug)]
pub struct Val { pub num: i64 }
}
%define api.value.type {Val}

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
| exp '\n'      { println!("{}", $1); }
| error '\n'    { yyerrok(); println!("recovered"); }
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
use std::io::Read;

struct CalcLexer<R: Read> {
    input: R,
    pushed: Vec<u8>,
    pos: usize,
}

impl<R: Read> CalcLexer<R> {
    fn get(&mut self) -> i32 {
        if let Some(b) = self.pushed.pop() {
            self.pos += 1;
            return b as i32;
        }
        let mut buf = [0u8; 1];
        match self.input.read(&mut buf) {
            Ok(1) => { self.pos += 1; buf[0] as i32 }
            _ => -1,
        }
    }
    fn unget(&mut self, b: i32) {
        if b >= 0 {
            self.pushed.push(b as u8);
            self.pos -= 1;
        }
    }
}

impl<R: Read> YyLexer for CalcLexer<R> {
    fn lex(&mut self, lval: &mut Val, lloc: &mut YyLoc) -> i32 {
        let mut c = self.get();
        lloc.first = lloc.last;
        lloc.last = lloc.first + 1;
        while c == ' ' as i32 || c == '\t' as i32 {
            c = self.get();
            lloc.first = lloc.last;
            lloc.last = lloc.first + 1;
        }
        match c {
            x if x <= 0 => YYEOF,
            _ if c == '+' as i32 || c == '-' as i32 || c == '*' as i32
                || c == '/' as i32 || c == '(' as i32 || c == ')' as i32
                || c == '\n' as i32 => c,
            _ if ('0' as i32..='9' as i32).contains(&c) => {
                let mut v: i64 = 0;
                while ('0' as i32..='9' as i32).contains(&c) {
                    v = v * 10 + (c - '0' as i32) as i64;
                    c = self.get();
                }
                if c > 0 { self.unget(c); }
                lval.num = v;
                NUM
            }
            c => c,
        }
    }
}

fn main() {
    let stdin = std::io::stdin();
    let lock = stdin.lock();
    let mut lexer = CalcLexer { input: lock, pushed: Vec::new(), pos: 0 };
    let mut on_err = |loc: &YyLoc, msg: &str| {
        let _ = loc;
        println!("{}", msg);
    };
    let rc = yyparse(&mut lexer, &mut on_err);
    std::process::exit(rc as i32);
}
