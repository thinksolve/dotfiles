# ~/.dotfiles/zsh/preferences.zsh

# All setopt, variables that affect zsh behavior, etc. — one place.

# ── History ─────────────────────────────────────────────────────
HISTFILE="${ZDOTDIR:-$HOME}/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000

# setopt hist_ignore_dups     # Ignore consecutive duplicate entries
setopt appendhistory        # Append new history instead of overwriting
setopt extendedhistory      # Save timestamps
setopt hist_find_no_dups
setopt hist_ignore_all_dups # Ignore ALL duplicate entries
setopt hist_ignore_space
setopt hist_reduce_blanks   # Remove extra spaces
setopt hist_verify
setopt incappendhistory     # Write commands incrementally as you type them
setopt sharehistory         # Share history among all sessions

# ── General behavior ───────────────────────────────────────────
setopt autocd               # Move to directories without cd
setopt auto_param_slash         # append / to completed directories
setopt ignore_eof               # don’t exit on Ctrl-D
setopt no_beep                  # silence is golden
setopt interactive_comments    # allow # comments in interactive shell

# ── Completion ─────────────────────────────────────────────────
setopt complete_in_word         # allow tab-completion mid-word
setopt always_to_end            # move cursor to end after completion

# ── Globbing ───────────────────────────────────────────────────
setopt extended_glob            # better pattern matching


# ── History: only persist successful commands ──
autoload -Uz add-zsh-hook
_hist_last=
_hist_zshaddhistory() { _hist_last=$1; return 2 }
_hist_precmd() {
  local rc=$?
  (( rc == 0 )) && [[ -n $_hist_last ]] && print -sr -- "${_hist_last%%$'\n'}"
  _hist_last=
}
add-zsh-hook zshaddhistory _hist_zshaddhistory
add-zsh-hook precmd _hist_precmd



