#!/bin/bash
# rust-calc 端到端对拍：同一语法/词法器/语料，C 参考实现 vs Rust 骨架实现。
# 验证：accept/reject、求值、verbose 错误消息文案、error 恢复流、返回码。
set -e
# 对拍段的返回码属被观察对象（解析错误 -> 1），不触发 set -e。
DIR="$(cd "$(dirname "$0")" && pwd)"
WORK=$(mktemp -d /tmp/rust-calc-XXXX)
trap 'rm -rf "$WORK"' EXIT

BISON=${BISON:-bison}
SKEL=${SKEL:-"$DIR/../../data/skeletons/lalr1.rust"}

echo "== 生成 =="
"$BISON" -o "$WORK/calc.c"      "$DIR/calc.y"
"$BISON" -o "$WORK/calc-err.c"  "$DIR/calc-err.y"
"$BISON" -S "$SKEL" -o "$WORK/calc.rs"     "$DIR/calc-rs.y"
"$BISON" -S "$SKEL" -o "$WORK/calc-err.rs" "$DIR/calc-err-rs.y"

echo "== 构建 C =="
gcc -O0 -w -o "$WORK/calc"     "$WORK/calc.c"
gcc -O0 -w -o "$WORK/calc-err" "$WORK/calc-err.c"

echo "== 构建 Rust =="
rustc --edition 2021 -O -o "$WORK/calc-rs"     "$WORK/calc.rs"
rustc --edition 2021 -O -o "$WORK/calc-err-rs" "$WORK/calc-err.rs"

echo "== 表一致性（calc.y：stock yacc.c vs lalr1.rust）=="
python3 "$DIR/parity_check.py" "$WORK/calc.c" "$WORK/calc.rs"

echo "== 对拍 =="
fail=0
for pair in "calc:corpus.txt" "calc-err:corpus-err.txt"; do
  bin="${pair%%:*}"
  corpus="${pair##*:}"
  set +e
  "$WORK/$bin"     < "$DIR/$corpus" > "$WORK/$bin.out.c";   rc_c=$?
  "$WORK/$bin-rs"  < "$DIR/$corpus" > "$WORK/$bin.out.rs";  rc_r=$?
  set -e
  # C 侧解析错误时 yyparse 返回 1（若 EOF 在最后未终止，getchar 阻塞无输入时
  # 返回 EOF -> 递归结束）。对拍以 stdout 逐字节一致为主，返回码仅提示。
  if diff -u "$WORK/$bin.out.c" "$WORK/$bin.out.rs" > "$WORK/$bin.diff"; then
    echo "[$bin/$corpus] stdout 一致 OK ($(wc -l < "$WORK/$bin.out.c") 行)"
  else
    echo "[$bin/$corpus] stdout 不一致："
    cat "$WORK/$bin.diff"
    fail=1
  fi
  echo "  返回码: c=$rc_c rs=$rc_r"
done
exit $fail
