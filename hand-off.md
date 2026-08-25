
# Project brief: Mini-Rebol in Common Lisp

I am experimenting with implementing a small, educational subset of **Rebol 2.7** in Common Lisp.

The purpose is **not** to produce a production-compatible Rebol implementation. The purpose is to understand Rebol's architecture, especially:

* Rebol's unusual evaluation model
* words and set-words
* blocks as both data and executable code
* dialects
* the `PARSE` dialect
* how Rebol can make embedded/user-defined DSLs central to the language

I want the implementation to remain **small, readable and hackable**, rather than becoming a conventional compiler/interpreter.

## Starting point

There is a current implementation in:

`mini-rebol.lisp`

It is a single Common Lisp source file containing:

* a Rebol-like reader
* Rebol-like values
* environments
* evaluator
* native functions
* functions
* a small PARSE interpreter
* REPL

The implementation is currently experimental and may still contain bugs. **Do not assume it is correct merely because it is syntactically plausible. Compile and test it with SBCL.**

## Development environment

I am using macOS on Apple Silicon with Homebrew.

I can install SBCL with:

```bash
brew install sbcl
```

The implementation should target ordinary Common Lisp and preferably run under SBCL.

## Important conceptual goal

The most important part of the project is understanding this distinction:

```text
Rebol values
     ↓
ordinary evaluation
     ↓
blocks / values
     ↓
a dialect interprets those values
```

In particular, `PARSE` should be thought of as a **dialect interpreter operating on ordinary Rebol values**, rather than as a special-purpose parser built into the host language.

That architectural distinction is important.

---

# Rebol examples I want to support

The original motivating example is:

```rebol
phone: [
    "(" 3 digits ")"
    3 digits "-" 4 digits
]
```

where `digits` is something like:

```rebol
digits: charset "0123456789"
```

and then:

```rebol
parse "(416)555-1234" phone
```

should succeed.

The implementation should eventually support enough of Rebol's PARSE dialect that examples like this work naturally.

---

# Current PARSE subset

The current implementation attempts to support:

```text
"literal"       exact string
word            named rule / charset
N rule          exactly N repetitions
some rule       one or more
any rule        zero or more
opt rule        zero or one
to rule         advance to rule
thru rule       advance through rule
skip            consume one character
end             require end of input
[ ... ]         sequence
|               alternative
```

This is only an approximation of Rebol's actual PARSE semantics.

Before adding more features, **compile and test what is already there**.

---

# Current language subset

The evaluator currently attempts to support:

### Values

* integers
* strings
* `true`
* `none`
* words
* set-words
* blocks
* functions
* native functions
* a simple representation of charsets

### Assignment

```rebol
x: 10
```

### Function definitions

```rebol
square: func [x] [x * x]
```

### Function calls

```rebol
square 5
```

### Anonymous functions

```rebol
does [print "hello"]
```

### Conditionals

```rebol
if condition [ ... ]

either condition [ ... ] [ ... ]
```

### Iteration

```rebol
repeat i 10 [ ... ]

foreach x [1 2 3] [ ... ]
```

### Native functions/operators

Currently things such as:

```rebol
print
probe
+
-
*
/
=
<
>
first
last
length?
charset
```

---

# Development philosophy

Please **do not immediately turn this into a large interpreter**.

I want to proceed incrementally.

For each feature:

1. Explain the relevant Rebol semantics.
2. Add the smallest implementation necessary.
3. Add tests.
4. Compile with SBCL.
5. Run the tests.
6. Only then proceed to the next feature.

Keep the implementation understandable enough that I can read it and learn from it.

When Rebol semantics are complicated, explain the difference between:

* what actual Rebol 2.7 does
* what our miniature implementation does
* what would be required to make the miniature implementation more faithful

---

# Testing requirement

Please create a test suite early.

I want to be able to run something like:

```bash
sbcl --script test-mini-rebol.lisp
```

and get a clear success/failure result.

At minimum, test:

```rebol
x: 10
x
```

```rebol
square: func [x] [x * x]
square 5
```

```rebol
repeat i 3 [print i]
```

and:

```rebol
digits: charset "0123456789"
parse "416-555-1234" [3 digits "-" 3 digits]
```

Also test failure cases.

---

# Important next milestone

The next major milestone is to make the following genuinely work:

```rebol
digits: charset "0123456789"

phone: [
    "(" 3 digits ")"
    3 digits "-" 4 digits
]

parse "(416)555-1234" phone
```

and preferably:

```rebol
parse "416-555-1234" [
    3 digits "-" 3 digits "-" 4 digits
]
```

The syntax should remain recognizably Rebol-like.

After that, I want to investigate more deeply how Rebol's `PARSE` dialect works, including its control words and branching.

---

# Broader research question

A major reason I am doing this is that I am interested in the historical and conceptual significance of Rebol's approach to **dialects / embedded DSLs**.

I want to understand whether Rebol was one of the earliest languages to make something like:

> embedded, user-definable DSLs/dialects

a central part of the language.

I am particularly interested in comparing Rebol's approach with:

* PEG
* parser combinators
* Lisp macros
* Forth
* Janet
* Common Lisp
* Prolog
* Red

Do not conflate Rebol's `PARSE` with PEG. They have similarities, but I want the actual semantics distinguished carefully.

---

# Current implementation

I will provide the current file:

`mini-rebol.lisp`

Please treat that file as the starting codebase.

The first thing you should do is:

1. inspect it
2. compile it under SBCL
3. report any compilation errors
4. fix them
5. create a test suite
6. verify the basic evaluator
7. verify the PARSE implementation
8. then continue development incrementally.

**Do not rewrite the whole project from scratch unless there is a compelling architectural reason.**

