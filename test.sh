function git_difft() {
  cd $HOME/.dotfiles

  git -c diff.external=difft diff HEAD~1 HEAD

}
