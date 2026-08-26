;;; test-mini-rebol.lisp
;;;
;;; Automated test suite for mini-rebol.lisp.
;;;
;;; Run:
;;;   sbcl --script test-mini-rebol.lisp
;;;
;;; Exits 0 if every DEFTEST passes (DEFGAP entries never affect the exit
;;; code -- they exist to document current, known limitations so we notice
;;; if/when they start passing).

;(load (merge-pathnames "mini-rebol.lisp" *load-pathname*))

(defun quit-lisp (code)
  "Exit with CODE, portably across the handful of CL implementations this
   file has actually been run under. Falls through to a no-op (returning to
   the REPL/toplevel) on anything else, e.g. when run interactively."
  #+sbcl (sb-ext:exit :code code)
  #+lispworks (lispworks:quit :status code)
  #+ccl (ccl:quit code)
  #+clisp (ext:exit code)
  #+allegro (excl:exit code :quiet t)
  #-(or sbcl lispworks ccl clisp allegro) nil)

(defparameter *pass-count* 0)
(defparameter *fail-count* 0)
(defparameter *gap-count* 0)

(define-condition test-failure (error)
  ((reason :initarg :reason :reader test-failure-reason)))

(defun fail (fmt &rest args)
  (error 'test-failure :reason (apply #'format nil fmt args)))

(defun check (pred fmt &rest args)
  (unless pred (apply #'fail fmt args)))

(defmacro deftest (name &body body)
  `(progn
     (format t "~&[TEST] ~A ... " ,name)
     (handler-case
         (progn ,@body (format t "OK~%") (incf *pass-count*))
       (test-failure (e) (format t "FAIL: ~A~%" (test-failure-reason e)) (incf *fail-count*))
       (error (e) (format t "FAIL (unexpected Lisp error): ~A~%" e) (incf *fail-count*)))))

(defmacro defgap (name description &body body)
  `(progn
     (format t "~&[GAP]  ~A~%       (~A)~%       ... " ,name ,description)
     (handler-case
         (progn ,@body (format t "NOTE: this now passes -- promote it to DEFTEST!~%") (incf *gap-count*))
       (error (e) (format t "confirmed still broken: ~A~%" e) (incf *gap-count*)))))

(defun rrun (source)
  "Tokenize and evaluate SOURCE in a fresh global environment; return the raw Lisp result."
  (let ((env (make-global-env)))
    (eval-values (tokenize source) env)))

;;; ---------------------------------------------------------------------
;;; Core evaluator
;;; ---------------------------------------------------------------------

(deftest "integer literal self-evaluates"
  (check (eql (rrun "42") 42) "expected 42"))

(deftest "assignment and word lookup"
  (let ((r (rrun "x: 10 x")))
    (check (eql r 10) "expected 10, got ~S" r)))

(deftest "func definition and call (prefix operator syntax)"
  (let ((r (rrun "square: func [x] [* x x] square 5")))
    (check (eql r 25) "expected 25, got ~S" r)))

(deftest "func definition and call (infix operator syntax)"
  (let ((r (rrun "square: func [x] [x * x] square 5")))
    (check (eql r 25) "expected 25, got ~S" r)))

(deftest "native arithmetic, prefix call at top level"
  (check (eql (rrun "+ 2 3") 5) "+ failed")
  (check (eql (rrun "- 5 2") 3) "- failed")
  (check (eql (rrun "* 3 4") 12) "* failed"))

(deftest "native arithmetic, infix call at top level"
  (check (eql (rrun "2 + 3") 5) "+ failed")
  (check (eql (rrun "5 - 2") 3) "- failed")
  (check (eql (rrun "3 * 4") 12) "* failed"))

(deftest "infix operators chain strictly left-to-right (no precedence)"
  (check (eql (rrun "1 + 2 * 3") 9) "expected (1+2)*3 = 9, got ~S" (rrun "1 + 2 * 3")))

(deftest "comparison natives"
  (check (eq (rrun "= 3 3") t) "= failed")
  (check (eq (rrun "< 2 3") t) "< failed")
  (check (eq (rrun "> 2 3") nil) "> failed"))

(deftest "paren forces evaluation of a nested call"
  (let ((r (rrun "print (+ 2 3)")))
    (check (eql r 5) "expected paren-wrapped call to evaluate to 5, got ~S" r)))

(deftest "a bare (unparenthesized) call works as a call argument"
  (let ((r (rrun "print + 2 3")))
    (check (eql r 5) "expected the argument itself to be evaluated as a call, got ~S" r)))

(deftest "an if condition may itself be an infix expression"
  (let ((r (rrun "if 1 + 1 = 2 [\"yes\"]")))
    (check (string= r "yes") "expected \"yes\", got ~S" r)))

(deftest "if true executes body, returns its value"
  (check (eql (rrun "if true [1 2 3]") 3) "if-true failed"))

(deftest "if false skips body, returns none"
  (check (null (rrun "if false [99]")) "if-false failed"))

(deftest "either, both branches"
  (check (eql (rrun "either true [1] [2]") 1) "either-true failed")
  (check (eql (rrun "either false [1] [2]") 2) "either-false failed"))

(deftest "none/false can appear inside a block without corrupting the reader"
  (let ((r (rrun "[1 none 2 3]")))
    (check (r-block-p r) "expected a block, got ~S" r)
    (check (equal (r-block-values r) '(1 nil 2 3)) "expected (1 NIL 2 3), got ~S" (r-block-values r))))

(deftest "none/false does not truncate the rest of a top-level program"
  (check (eql (rrun "x: none y: 5 y") 5) "expected the program to continue past NONE"))

(deftest "repeat loop executes body N times with side effects"
  (let ((out (with-output-to-string (*standard-output*) (rrun "repeat i 3 [print i]"))))
    (check (string= out (format nil "1~%2~%3~%")) "unexpected output ~S" out)))

(deftest "foreach loop iterates a block with side effects"
  (let ((out (with-output-to-string (*standard-output*) (rrun "foreach x [1 2 3] [print x]"))))
    (check (string= out (format nil "1~%2~%3~%")) "unexpected output ~S" out)))

(deftest "does anonymous function, invoked via paren-wrapped assignment"
  (let ((out (with-output-to-string (*standard-output*) (rrun "f: (does [print \"hi\"]) f"))))
    (check (string= out (format nil "~A~%" (rebol-string "hi"))) "unexpected output ~S" out)))

(deftest "does anonymous function, assigned without parens"
  (let ((out (with-output-to-string (*standard-output*) (rrun "f: does [print \"hi\"] f"))))
    (check (string= out (format nil "~A~%" (rebol-string "hi"))) "unexpected output ~S" out)))

(deftest "set-word RHS evaluates a bare (unparenthesized) function call"
  (let ((r (rrun "digits: charset \"0123456789\" parse \"1234567890\" [10 digits]")))
    (check (eq r t) "expected successful parse, got ~S" r)))

(deftest "undefined word signals a Lisp error"
  (let ((errored (handler-case (progn (rrun "totally-undefined-word") nil) (error () t))))
    (check errored "expected an error to be signalled for an undefined word")))

;;; ---------------------------------------------------------------------
;;; PARSE
;;; ---------------------------------------------------------------------

(deftest "parse: charset call must be paren-wrapped, then digit-group match succeeds"
  (let ((r (rrun "digits: (charset \"0123456789\") parse \"416-555-1234\" [3 digits \"-\" 3 digits \"-\" 4 digits]")))
    (check (eq r t) "expected T, got ~S" r)))

(deftest "parse: original motivating phone-number example"
  (let ((r (rrun "digits: (charset \"0123456789\") parse \"(416)555-1234\" [\"(\" 3 digits \")\" 3 digits \"-\" 4 digits]")))
    (check (eq r t) "expected T, got ~S" r)))

(deftest "parse: rejects input that doesn't fully match (failure case)"
  (let ((r (rrun "digits: (charset \"0123456789\") parse \"abc\" [3 digits]")))
    (check (null r) "expected NIL/none for a mismatch, got ~S" r)))

(deftest "parse: rejects a partial match that doesn't consume all input (failure case)"
  (let ((r (rrun "digits: (charset \"0123456789\") parse \"416-555-1234\" [3 digits \"-\" 3 digits]")))
    (check (null r) "expected NIL/none (trailing \"-1234\" unconsumed), got ~S" r)))

(deftest "parse: some/any/opt/to/thru/skip/end combinators"
  (check (eq (rrun "digits: (charset \"0123456789\") parse \"111\" [some digits end]") t) "some failed")
  (check (eq (rrun "digits: (charset \"0123456789\") parse \"\" [any digits end]") t) "any-on-empty failed")
  (check (eq (rrun "digits: (charset \"0123456789\") parse \"1\" [opt digits end]") t) "opt failed")
  (check (eq (rrun "parse \"xxAB\" [to \"AB\" \"AB\"]") t) "to failed")
  (check (eq (rrun "parse \"xxAB\" [thru \"AB\"]") t) "thru failed")
  (check (eq (rrun "parse \"ab\" [skip skip end]") t) "skip failed"))

(deftest "parse: rules may be a named block (word), not just an inline block"
  (let ((r (rrun "digits: charset \"0123456789\" phone: [\"(\" 3 digits \")\" 3 digits \"-\" 4 digits] parse \"(416)555-1234\" phone")))
    (check (eq r t) "expected T, got ~S" r)))

;;; ---------------------------------------------------------------------
;;; Known gaps -- current limitations, deliberately not fixed yet.
;;; These never fail the suite; they just report whether the gap is
;;; still open, so we notice automatically if a future change closes it.
;;; None known at present.
;;; ---------------------------------------------------------------------

;;; ---------------------------------------------------------------------
;;; Summary
;;; ---------------------------------------------------------------------

(format t "~%~%==================== SUMMARY ====================~%")
(format t "PASS: ~A   FAIL: ~A   KNOWN GAPS: ~A~%" *pass-count* *fail-count* *gap-count*)
(format t "===================================================~%")

(if (zerop *fail-count*)
    (progn (format t "All tests passed.~%") #-lispworks (quit-lisp 0))
    (progn (format t "SOME TESTS FAILED.~%") #-lispworks (quit-lisp 1)))


