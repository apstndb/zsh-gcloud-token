# spec/spec_helper.sh

zmodload zsh/datetime 2>/dev/null || :

# Seed a fresh test cache so sourcing the plugin does not start a background lookup.
export XDG_CACHE_HOME="${SHELLSPEC_TMPBASE}/xdg_cache"
mkdir -p "$XDG_CACHE_HOME/gcloud-token-zsh"
printf '0\n' > "$XDG_CACHE_HOME/gcloud-token-zsh/expiry"
