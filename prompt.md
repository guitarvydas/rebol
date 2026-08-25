---

## One additional recommendation

I'd give Claude the actual `.lisp` file as a project attachment rather than pasting the source into the project instructions.

The most useful initial prompt to Claude would then simply be:

> **Read the project brief and `mini-rebol-fixed.lisp`. Before making any changes, compile the existing implementation with SBCL, identify all compilation errors, fix them, and create a small automated test suite. Do not add new language features yet. Report what works and what doesn't.**

That will put the project in a much better state than asking it immediately to extend the PARSE implementation.

---

Read `hand-off.md`. The target working file is `mini-rebol.lisp`. Before making any changes to `mini-rebol.lisp`, compile the existing implementation with SBCL, identify all compilation errors, fix them, and create a small automated test suite. Do not add new language features yet. Report what works and what doesn't.**
