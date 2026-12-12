 # MyP Compiler
  
  A small compiler written in C with **Flex** and **Bison** (ENSEIRB-MATMECA, S7 compilation project).
  It translates programs written in a simple imperative language (`.myp`) into **P-Code**, emitted as
  C code and then compiled with `gcc`.
  
  ## Features
  - `int` and `float` variables, arithmetic expressions
  - Boolean expressions (`&&`, `||`, `!`, `=`, `!=`, `<`, `>`)
  - Control flow: `if` / `else`, `while`
  - Nested blocks and functions
  - Symbol table and string table

  ## Lazy boolean evaluation
  Boolean expressions use **short-circuit evaluation**: instead of pushing 0/1 on the stack and
  evaluating the whole expression, `&&` and `||` generate direct jumps to the right label as soon as
  the result is known.
  Arithmetic expressions can also be used as conditions: `value_exp_check` tells apart a boolean
  expression (whose `type_value` is its jump label) from an `INT`/`FLOAT` expression, and generates
  the needed branches for the latter.

  ## Build & run
  Requires `flex`, `bison` and `gcc`.

  ```bash
  make                # builds the compiler ./myp
  make ex1.1          # compiles Examples/ex1.1.myp → Examples/ex1.1
  ./Examples/ex1.1
  make clean
