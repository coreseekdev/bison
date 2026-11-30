#!/usr/bin/env python3
"""表一致性验证：stock yacc.c 输出 vs lalr1.rust 输出，九表+translate 逐值比对。

用法: parity_check.py <c_file> <rs_file>
表格由 bison 核心算出（骨架只做格式化），此脚本证明 Rust 骨架没有丢值/改值。
"""
import re
import sys

TABLES = ["yypact", "yydefact", "yypgoto", "yydefgoto", "yytable",
          "yycheck", "yyr1", "yyr2", "yystos", "yytranslate"]


def extract_c_ints(text, name):
    # static const yytype_int8 yypact[] = { ... };  或  static const int yypact[] = {...};
    m = re.search(r"static const [\w ]+ %s\[\]\s*=\s*\{(.*?)\};" % name, text, re.S)
    if not m:
        raise SystemExit(f"C: table {name} not found")
    return [int(x) for x in re.findall(r"-?\d+", m.group(1))]


def extract_rs_ints(text, name):
    # pub static YYPACT: &[i16] = &[ ... ];
    m = re.search(r"pub static %s: &\[i\d+\]\s*=\s*&\[(.*?)\];" % name.upper(), text, re.S)
    if not m:
        raise SystemExit(f"Rust: table {name} not found")
    return [int(x) for x in re.findall(r"-?\d+", m.group(1))]


def main():
    c_text = open(sys.argv[1]).read()
    rs_text = open(sys.argv[2]).read()
    failures = 0
    for t in TABLES:
        cv = extract_c_ints(c_text, t)
        rv = extract_rs_ints(rs_text, t)
        status = "OK" if cv == rv else "MISMATCH"
        if cv != rv:
            failures += 1
            for i, (a, b) in enumerate(zip(cv, rv)):
                if a != b:
                    print(f"  {t}[{i}]: c={a} rs={b}")
                    break
            print(f"  len: c={len(cv)} rs={len(rv)}")
        print(f"{t:12s} c={len(cv):6d}  rs={len(rv):6d}  {status}")
    # 常量
    consts = {
        "YYFINAL": (r"#define YYFINAL\s+(\d+)", r"pub const YYFINAL: usize = (\d+);"),
        "YYNTOKENS": (r"#define YYNTOKENS\s+(\d+)", r"pub const YYNTOKENS: usize = (\d+);"),
        "YYNSTATES": (r"#define YYNSTATES\s+(\d+)", r"pub const YYNSTATES: usize = (\d+);"),
        "YYLAST": (r"#define YYLAST\s+(\d+)", r"pub const YYLAST: usize = (\d+);"),
    }
    for k, (cp, rp) in consts.items():
        cv = re.search(cp, c_text)
        rv = re.search(rp, rs_text)
        ok = cv and rv and cv.group(1) == rv.group(1)
        if not ok:
            failures += 1
        print(f"{k:12s} c={cv.group(1) if cv else '?':>6s}  rs={rv.group(1) if rv else '?':>6s}  {'OK' if ok else 'MISMATCH'}")
    sys.exit(1 if failures else 0)


main()
