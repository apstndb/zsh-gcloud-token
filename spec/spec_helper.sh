# spec/spec_helper.sh

zmodload zsh/datetime 2>/dev/null || :

# Use a temporary directory that is guaranteed to exist
export XDG_CACHE_HOME="${SHELLSPEC_TMPBASE}/xdg_cache"
mkdir -p "$XDG_CACHE_HOME"