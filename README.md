Yes — `M-x eval-buffer` on the file works and takes effect immediately in your running Emacs (no restart needed). A few practical notes:

- **Quick/one-off**: paste the code into any buffer (or the `*scratch*` buffer) and `M-x eval-buffer`, or put point after each top-level form and press `C-x C-e` (evaluates just that form — handy for re-evaluating one function after a tweak without re-running the whole file).
- **Permanent setup**: save it as e.g. `~/.emacs.d/t2t-view.el`, then in your `init.el` add:
  ```elisp
  (load "~/.emacs.d/t2t-view.el")
  ```
  or just paste the whole block directly into `init.el` — either way it gets evaluated automatically on every Emacs startup from then on.
- **Before it'll actually work**, set `t2t-view-command` to wherever your T2T binary/script actually lives (it defaults to the bare string `"t2t"`, which only works if that's on your `$PATH`):
  ```elisp
  (setq t2t-view-command "/path/to/t2t")
  ```
  You can do this with a `setq` right after the `load`, or interactively via `M-x customize-group RET t2t-view RET`.
- The `global-set-key` calls at the bottom take effect as soon as that form is evaluated — so after `eval-buffer`, `C-c t v` and `C-c t t` are live right away, in every buffer, for the rest of the session (or permanently, if it's in `init.el`).
