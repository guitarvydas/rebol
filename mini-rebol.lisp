;(defpackage :mini-rebol (:use :cl))
;(in-package :mini-rebol)
(defstruct r-word name)
(defstruct r-set-word name)
(defstruct r-block values)
(defstruct r-function args body env)
(defstruct (r-native (:constructor make-r-native (fn arity &optional infix))) fn arity infix)
(defstruct (r-env (:constructor make-r-env (parent))) parent (table (make-hash-table :test #'equal)))

(defun env-find (e n) 
  (cond 
   ((null e) nil) 
   ((nth-value 1 (gethash (string-downcase n) (r-env-table e))) e) 
   (t (env-find (r-env-parent e) n))))

(defun env-get (e n) (let ((w (env-find e n))) (if w (gethash (string-downcase n) (r-env-table w)) (error "Undefined word: ~A" n))))
(defun env-set (e n v) (setf (gethash (string-downcase n) (r-env-table e)) v) v)
(defun whitespace-p (c) (member c '(#\Space #\Tab #\Newline #\Return)))
(defun delimiter-p (c) (or (whitespace-p c) (member c '(#\[ #\] #\( #\) #\" #\;))))

(defun number-token (s) 
  (cond 
   ((and (> (length s) 0) (every #'digit-char-p s)) (parse-integer s))
   ((find #\. s) (ignore-errors (read-from-string s))) 
   (t nil)))

(defun tokenize (source)
  (labels ((read-seq (i terminator)
             (let ((out '()) (n (length source)))
               (loop
                 (multiple-value-bind (tok j) (read-token i)
                   (when (eq tok :eof) (if terminator (error "Unterminated block") (return (values (nreverse out) j))))
                   (when (and terminator (eq tok terminator)) (return (values (nreverse out) (1+ j))))
                   (cond 
                    ((eq tok :open) (multiple-value-bind (v k) 
                                        (read-seq (1+ j) :close) 
                                      (push (make-r-block :values v) out) (setf i k)))
                    ((eq tok :paren-open) (multiple-value-bind (v k) 
                                              (read-seq (1+ j) :paren-close) 
                                            (push (list :paren v) out) (setf i k)))
                    ((member tok '(:close :paren-close)) (error "Unexpected delimiter"))
                    (t (push tok out) (setf i j)))))))
           (read-token (i)
             (let ((n (length source)))
               (loop while (and (< i n) (whitespace-p (char source i))) do (incf i))
               (when (>= i n) (return-from read-token (values :eof i)))
               (when (char= (char source i) #\;) 
                 (loop while (and (< i n) (not (char= (char source i) #\Newline)))
                       do (incf i)) 
                 (return-from read-token (read-token i)))
               (case (char source i)
                 (#\[ (values :open i)) (#\] (values :close i)) (#\( (values :paren-open i)) (#\) (values :paren-close i))
                 (#\" (let ((o (make-string-output-stream)) (j (1+ i)))
			(loop (when (>= j n) (error "Unterminated string"))
			 (let ((c (char source j)))
			   (cond
			     ((char= c #\") (return (values (get-output-stream-string o) (1+ j))))
			     ((char= c #\\) (incf j) (write-char (char source j) o))
			     (t (write-char c o)))) (incf j))))
                 (t (let ((start i))
		      (loop while (and (< i n) (not (delimiter-p (char source i))))
			    do (incf i))
		      (let* ((raw (subseq source start i))
			     (setp (and (> (length raw) 1)
					(char= (char raw (1- (length raw))) #\:)))
			     (name (if setp (subseq raw 0 (1- (length raw))) raw))
			     (num (number-token raw)))
			(cond
			  (setp (values (make-r-set-word :name name) i))
			  ((string-equal raw "true") (values t i))
			  ((or (string-equal raw "false") (string-equal raw "none")) (values nil i))
			  (num (values num i))
			  (t (values (make-r-word :name name) i))))))))))
    (car (multiple-value-list (read-seq 0 nil)))))

(defun truthy-p (x) (not (null x)))

(defun call-function (f args)
  (cond
    ((r-native-p f) (apply (r-native-fn f) args))
    ((r-function-p f)
     (let ((l (make-r-env (r-function-env f))))
       (loop for n in (r-function-args f)
	     for v in args do (env-set l n v))
       (eval-values (r-block-values (r-function-body f)) l)))
    (t (error "Not callable"))))

(defun infix-native-p (w e)
  "T (returning the native itself) if word W currently names an infix (op!)
   native in E. Unbound words are simply not infix, rather than an error."
  (and (r-word-p w)
       (let ((f (ignore-errors (env-get e (r-word-name w)))))
         (and (r-native-p f) (r-native-infix f) f))))

(defun eval-base (v e i)
  "Evaluate a single base value at index I: a word (looked up, or called
   with its arguments if it names a native/function), a paren-expression,
   or a self-evaluating literal. Returns (values result new-index)."
  (let ((x (nth i v)))
    (cond
     ((r-word-p x)
      (let ((f (env-get e (r-word-name x))))
        (cond
         ((r-native-p f) (multiple-value-bind (args j) (eval-arg-list v e (1+ i) (r-native-arity f)) 
                           (values (call-function f args) j)))
         ((r-function-p f) (multiple-value-bind (args j) (eval-arg-list v e (1+ i) (length (r-function-args f)))
                             (values (call-function f args) j)))
         (t (values f (1+ i))))))
     ((and (consp x) (eq (first x) :paren)) (values (eval-values (second x) e) (1+ i)))
     (t (values x (1+ i))))))

(defun eval-value-chain (v e i)
  "Evaluate one base value, then fold in any immediately following chain of
   infix operators (Rebol has no operator precedence: it is strictly
   left-to-right, e.g. `1 + 2 * 3` is (1+2)*3, not 1+(2*3))."
  (multiple-value-bind (result i) (eval-base v e i)
    (loop
      (let ((f (and (< i (length v)) (infix-native-p (nth i v) e))))
        (unless f (return))
        (multiple-value-bind (right j) (eval-base v e (1+ i))
          (setf result (call-function f (list result right)) i j))))
    (values result i)))

(defun eval-arg-list (v e start count)
  "Gather COUNT argument values for a call, each a full EVAL-FORM (so an
   argument may itself be a call, an infix expression, or a special form)."
  (let ((args '()) (i start))
    (dotimes (k count)
      (when (>= i (length v)) (error "Not enough arguments"))
      (multiple-value-bind (val j) (eval-form v e i)
        (push val args) (setf i j)))
    (values (nreverse args) i)))

(defun eval-form (v e i)
  "Evaluate one full Rebol form starting at index I of token vector V --
   either a special form (SET-WORD, DOES, IF, EITHER, REPEAT, FOREACH,
   PARSE) or an ordinary value/call/infix-chain. Returns (values result
   new-index). This is the single evaluation primitive: it is used for the
   top-level sequence, for function-call arguments, and for set-word
   right-hand sides, so any of those positions can hold any of the above."
  (let ((n (length v)) (x (nth i v)))
    (cond
     ((r-set-word-p x)
      (when (= (1+ i) n) (error "Missing value"))
      (let ((next (nth (1+ i) v)))
        (if (and (r-word-p next) (string-equal (r-word-name next) "func"))
            (progn (when (> (+ i 4) n) (error "FUNC needs [args] [body]"))
                   (let ((a (nth (+ i 2) v)) (b (nth (+ i 3) v)))
                     (unless (and (r-block-p a) (r-block-p b)) (error "FUNC needs [args] [body]"))
                     (let ((fn (make-r-function :args (mapcar #'r-word-name (r-block-values a)) :body b :env e)))
                       (env-set e (r-set-word-name x) fn)
                       (values fn (+ i 4)))))
            (multiple-value-bind (z j) (eval-form v e (1+ i))
              (env-set e (r-set-word-name x) z)
              (values z j)))))
     ((and (r-word-p x) (string-equal (r-word-name x) "does"))
      (let ((b (nth (1+ i) v)))
        (unless (r-block-p b) (error "DOES needs [body]"))
        (values (make-r-function :args nil :body b :env e) (+ i 2))))
     ((and (r-word-p x) (string-equal (r-word-name x) "if"))
      (multiple-value-bind (c j) (eval-form v e (1+ i))
        (let ((b (nth j v)))
          (unless (r-block-p b) (error "IF needs [body]"))
          (values (if (truthy-p c) (eval-values (r-block-values b) e) nil) (1+ j)))))
     ((and (r-word-p x) (string-equal (r-word-name x) "either"))
      (multiple-value-bind (c j) (eval-form v e (1+ i))
        (let ((a (nth j v)) (b (nth (1+ j) v)))
          (unless (and (r-block-p a) (r-block-p b)) (error "EITHER needs two blocks"))
          (values (eval-values (r-block-values (if (truthy-p c) a b)) e) (+ j 2)))))
     ((and (r-word-p x) (string-equal (r-word-name x) "repeat"))
      (let ((w (nth (1+ i) v)))
        (unless (r-word-p w) (error "REPEAT needs word count [body]"))
        (multiple-value-bind (count j) (eval-form v e (+ i 2))
          (let ((b (nth j v)) (result nil))
            (unless (and (integerp count) (r-block-p b)) (error "REPEAT needs word count [body]"))
            (dotimes (k count) (env-set e (r-word-name w) (1+ k)) (setf result (eval-values (r-block-values b) e)))
            (values result (1+ j))))))
     ((and (r-word-p x) (string-equal (r-word-name x) "foreach"))
      (let ((w (nth (1+ i) v)))
        (unless (r-word-p w) (error "FOREACH needs word block [body]"))
        (multiple-value-bind (seq j) (eval-form v e (+ i 2))
          (let ((b (nth j v)) (result nil))
            (unless (and (r-block-p seq) (r-block-p b)) (error "FOREACH needs word block [body]"))
            (dolist (z (r-block-values seq)) (env-set e (r-word-name w) z) (setf result (eval-values (r-block-values b) e)))
            (values result (1+ j))))))
     ((and (r-word-p x) (string-equal (r-word-name x) "parse"))
      (multiple-value-bind (input j) (eval-form v e (1+ i))
        (let ((rules (nth j v)))
          (when (r-word-p rules) (setf rules (env-get e (r-word-name rules))))
          (unless (and (stringp input) (r-block-p rules)) (error "PARSE needs string and [rules]"))
          (values (parse-input input rules e) (1+ j)))))
     (t (eval-value-chain v e i)))))

(defun eval-values (v e)
  "Evaluate a sequence of forms, returning the value of the last one."
  (let ((i 0) (result nil) (n (length v)))
    (loop while (< i n) do
      (multiple-value-bind (r j) (eval-form v e i) (setf result r i j)))
    result))

(defun install-native (e name arity f &optional infix) (env-set e name (make-r-native f arity infix)))

(defun install-core (e)
  (install-native e "print" 1 (lambda (x)
				(format t "~A~%" (rebol-string x)) x))
  (install-native e "+" 2 #'+ t)
  (install-native e "-" 2 #'- t)
  (install-native e "*" 2 #'* t)
  (install-native e "/" 2 #'/ t)
  (install-native e "=" 2 (lambda (a b) (if (equal a b) t nil)) t)
  (install-native e "<" 2 (lambda (a b) (if (< a b) t nil)) t)
  (install-native e ">" 2 (lambda (a b) (if (> a b) t nil)) t)
  (install-native e "charset" 1 (lambda (s) (list :charset s))) e)

(defun rebol-string (x)
  (cond
    ((null x) "none")
    ((eq x t) "true")
    ((stringp x) (format nil "~S" x))
    ((r-word-p x) (r-word-name x))
    ((r-set-word-p x) (format nil "~A:" (r-set-word-name x)))
    ((r-block-p x) (format nil "[~{~A~^ ~}]" (mapcar #'rebol-string (r-block-values x))))
    ((r-function-p x) "<function>")
    ((r-native-p x) "<native>")
    ((and (consp x) (eq (first x) :charset)) "<charset>")
    (t (princ-to-string x))))

(defun parse-rule (rule input pos env)
  (cond
    ((stringp rule)
     (let ((l (length rule)))
       (if (and (<= (+ pos l) (length input))
		(string= rule input :start2 pos :end2 (+ pos l)))
	   (values t (+ pos l))
	   (values nil pos))))
    ((integerp rule) (if (<= rule (- (length input) pos))
			 (values t (+ pos rule))
			 (values nil pos)))
    ((r-word-p rule) (let ((x (env-get env (r-word-name rule))))
		       (if (and (consp x) (eq (first x) :charset))
			   (if (and (< pos (length input))
				    (find (char input pos) (second x) :test #'char=))
			       (values t (1+ pos)) (values nil pos))
			   (parse-rule x input pos env))))
    ((r-block-p rule) (parse-seq (r-block-values rule) input pos env))
    (t (values nil pos))))

(defun parse-seq (rules input position env)
  "Interpret RULES as a small Rebol PARSE dialect."
  (let ((p position) (i 0) (n (length rules)))
    (loop while (< i n) do
      (let ((r (nth i rules)))
        (cond
         ;; choice: try the rest from the original position
         ((and (r-word-p r) (string= (string-downcase (r-word-name r)) "|"))
          (return-from parse-seq (parse-seq (subseq rules (1+ i)) input position env)))
         ;; N rule
         ((and (integerp r) (< (1+ i) n))
          (dotimes (k r)
            (multiple-value-bind (ok q) (parse-rule (nth (1+ i) rules) input p env)
              (unless ok (return-from parse-seq (values nil position)))
              (setf p q)))
          (incf i 2))
         ;; some/any/opt/to/thru
         ((and (r-word-p r) (member (string-downcase (r-word-name r)) '("some" "any" "opt" "to" "thru") :test #'string=))
          (let ((op (string-downcase (r-word-name r))) (sub (nth (1+ i) rules)))
            (cond
             ((string= op "some")
              (multiple-value-bind (ok q) (parse-rule sub input p env)
                (unless ok (return-from parse-seq (values nil position))) (setf p q))
              (loop (multiple-value-bind (ok q) (parse-rule sub input p env) (if (and ok (> q p)) (setf p q) (return)))))
             ((string= op "any")
              (loop (multiple-value-bind (ok q) (parse-rule sub input p env) (if (and ok (> q p)) (setf p q) (return)))))
             ((string= op "opt")
              (multiple-value-bind (ok q) (parse-rule sub input p env) (when ok (setf p q))))
             ((string= op "to")
              (loop while (< p (length input)) 
                    do (multiple-value-bind (ok q) (parse-rule sub input p env) (declare (ignore q)) (if ok (return) (incf p)))))
             ((string= op "thru")
              (loop while (< p (length input))
                    do (multiple-value-bind (ok q) (parse-rule sub input p env) (if ok (progn (setf p q) (return)) (incf p))))))
          (incf i 2)))
         ;; skip
         ((and (r-word-p r) (string= (string-downcase (r-word-name r)) "skip"))
          (if (< p (length input)) (incf p) (return-from parse-seq (values nil position))) (incf i))
         ;; end
         ((and (r-word-p r) (string= (string-downcase (r-word-name r)) "end"))
          (if (= p (length input)) (incf i) (return-from parse-seq (values nil position))))
         ;; ordinary rule
         (t
          (multiple-value-bind (ok q) (parse-rule r input p env)
            (unless ok (return-from parse-seq (values nil position)))
            (setf p q) (incf i))))))
    (values t p)))

(defun parse-input (input rules env)
  (multiple-value-bind (ok p) (parse-seq (r-block-values rules) input 0 env) 
    (and ok (= p (length input)))))

(defun make-global-env () (install-core (make-r-env nil)))

(defun repl ()
  (let ((env (make-global-env)))
    (format t "~%Mini-Rebol -- Common Lisp~%Type quit to exit.~%~%")
    (loop
     (format t "MINI-REBOL> ")
     (finish-output)
     (let ((line (read-line *standard-input* nil nil)))
       (when (null line) (return))
       (when (string-equal (string-trim '(#\Space #\Tab) line) "quit") (return))
       (handler-case
	   (format t "=> ~A~%" (rebol-string (eval-values (tokenize line) env)))
	 (error (e) (format t "ERROR: ~A~%" e)))))))

(defun main () (repl))

#+sbcl (when (member "--script" sb-ext:*posix-argv* :test #'string=) (main))
