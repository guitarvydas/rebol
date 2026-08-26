;;; t2t-view.el --- Shell out to T2T for a condensed view -*- lexical-binding: t; -*-

(defgroup t2t-view nil
  "Shell buffer/region out to the T2T tool for a condensed view."
  :group 'tools)

(defcustom t2t-view-command "t2t"
  "Shell command to run. Reads source on stdin, writes condensed view on stdout."
  :type 'string)

(defcustom t2t-view-command-args nil
  "Extra CLI args to pass to `t2t-view-command'."
  :type '(repeat string))

(defvar-local t2t-view--original nil
  "Buffer-local stash of the pre-toggle source, used by `t2t-view-toggle-in-place'.")

(defun t2t-view--run (text)
  "Pipe TEXT through `t2t-view-command'; return its stdout as a string."
  (with-temp-buffer
    (insert text)
    (let ((exit-code (apply #'call-process-region
                             (point-min) (point-max)
                             t2t-view-command t t nil
                             t2t-view-command-args)))
      (unless (zerop exit-code)
        (error "%s exited %s: %s" t2t-view-command exit-code (buffer-string)))
      (buffer-string))))

;;;###autoload
(defun t2t-view-region-or-buffer ()
  "Shell the region (or whole buffer) out to T2T; show the result read-only
in a `*T2T View*' side window. Non-destructive -- source buffer is untouched."
  (interactive)
  (let* ((text (if (use-region-p)
                    (buffer-substring-no-properties (region-beginning) (region-end))
                  (buffer-string)))
         (mode major-mode)
         (result (t2t-view--run text))
         (out-buf (get-buffer-create "*T2T View*")))
    (with-current-buffer out-buf
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert result)
        (funcall mode)
        (setq buffer-read-only t)))
    (display-buffer out-buf
                     '((display-buffer-reuse-window display-buffer-in-side-window)
                       (side . right) (window-width . 0.5)))))

;;;###autoload
(defun t2t-view-toggle-in-place ()
  "Toggle the CURRENT buffer's text between source and T2T's condensed view.
Destructive: only safe if you don't edit while in the condensed view --
T2T is not assumed invertible, so toggling back just restores the stashed
original, discarding any edits made to the condensed text."
  (interactive)
  (if t2t-view--original
      (let ((orig t2t-view--original))
        (setq t2t-view--original nil)
        (erase-buffer)
        (insert orig))
    (let ((orig (buffer-string)))
      (erase-buffer)
      (insert (t2t-view--run orig))
      (setq t2t-view--original orig))))

(global-set-key (kbd "C-c t v") #'t2t-view-region-or-buffer)
(global-set-key (kbd "C-c t t") #'t2t-view-toggle-in-place)

(provide 't2t-view)
