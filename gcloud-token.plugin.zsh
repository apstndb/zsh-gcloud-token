# gcloud-token.plugin.zsh
# GCP access token expiration tracker for Zsh.

zmodload zsh/datetime
zmodload zsh/mathfunc
zmodload zsh/stat
autoload -Uz add-zsh-hook

# --- Configuration ---
GCLOUD_TOKEN_INFO=""
_GCLOUD_TOKEN_EXPIRY_EPOCH=0
_GCLOUD_TOKEN_LAST_LOADED_MTIME=0
_GCLOUD_TOKEN_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/gcloud-token-zsh"
_GCLOUD_TOKEN_CACHE_FILE="$_GCLOUD_TOKEN_CACHE_DIR/expiry"
_GCLOUD_TOKEN_LOCK_FILE="$_GCLOUD_TOKEN_CACHE_FILE.lock"

: ${GCLOUD_TOKEN_EXPIRED_FORMAT:="expired"}
: ${GCLOUD_TOKEN_LOADING_FORMAT:="..."}
: ${GCLOUD_TOKEN_VALID_FORMAT:="token_expiry: {{expiry}} remains: {{remains}}"}
: ${GCLOUD_TOKEN_DATE_FORMAT:="%Y-%m-%dT%H:%M:%S%z"}
: ${GCLOUD_TOKEN_COLOR_NORMAL:="%F{green}"}
: ${GCLOUD_TOKEN_COLOR_WARNING:="%F{yellow}"}
: ${GCLOUD_TOKEN_COLOR_CRITICAL:="%F{red}"}
: ${GCLOUD_TOKEN_WARNING_THRESHOLD:=1200} # 20 minutes
: ${GCLOUD_TOKEN_CRITICAL_THRESHOLD:=300} # 5 minutes

# --- Formatting ---

function _gcloud_token_format_duration() {
    local remains=$1
    if (( remains <= 0 )); then echo "0s"; return; fi
    local d=$(( remains / 86400 )) h=$(( (remains % 86400) / 3600 )) m=$(( (remains % 3600) / 60 )) s=$(( remains % 60 ))
    local res=""
    (( d > 0 )) && res+="${d}d"; (( h > 0 )) && res+="${h}h"; (( m > 0 )) && res+="${m}m"; (( s > 0 )) && res+="${s}s"
    echo "$res"
}

function _gcloud_token_update_prompt_var() {
    if (( _GCLOUD_TOKEN_EXPIRY_EPOCH == 0 )); then
        GCLOUD_TOKEN_INFO="$GCLOUD_TOKEN_EXPIRED_FORMAT"
    elif (( _GCLOUD_TOKEN_EXPIRY_EPOCH <= EPOCHSECONDS )); then
        GCLOUD_TOKEN_INFO="$GCLOUD_TOKEN_EXPIRED_FORMAT"
    else
        local remains=$(( _GCLOUD_TOKEN_EXPIRY_EPOCH - EPOCHSECONDS ))
        local expiry_fmt duration color

        if (( remains < GCLOUD_TOKEN_CRITICAL_THRESHOLD )); then
            color="$GCLOUD_TOKEN_COLOR_CRITICAL"
        elif (( remains < GCLOUD_TOKEN_WARNING_THRESHOLD )); then
            color="$GCLOUD_TOKEN_COLOR_WARNING"
        else
            color="$GCLOUD_TOKEN_COLOR_NORMAL"
        fi

        strftime -s expiry_fmt "$GCLOUD_TOKEN_DATE_FORMAT" $_GCLOUD_TOKEN_EXPIRY_EPOCH
        duration=$(_gcloud_token_format_duration $remains)
        
        # Apply color only to the duration part
        local colored_duration="${color}${duration}%f"
        
        GCLOUD_TOKEN_INFO="${GCLOUD_TOKEN_VALID_FORMAT//\{\{expiry\}\}/$expiry_fmt}"
        GCLOUD_TOKEN_INFO="${GCLOUD_TOKEN_INFO//\{\{remains\}\}/$colored_duration}"
    fi
}

# --- Operations ---

function _gcloud_token_load_cache() {
    local current_mtime=0
    if [[ -f "$_GCLOUD_TOKEN_CACHE_FILE" ]]; then
        current_mtime=$(zstat +mtime "$_GCLOUD_TOKEN_CACHE_FILE")
        if (( current_mtime > _GCLOUD_TOKEN_LAST_LOADED_MTIME )); then
            _GCLOUD_TOKEN_EXPIRY_EPOCH=$(<"$_GCLOUD_TOKEN_CACHE_FILE")
            _GCLOUD_TOKEN_LAST_LOADED_MTIME=$current_mtime
        fi
    else
        _GCLOUD_TOKEN_EXPIRY_EPOCH=0
        _GCLOUD_TOKEN_LAST_LOADED_MTIME=0
    fi
    _gcloud_token_update_prompt_var
}

function _gcloud_token_refresh_sync() {
    local expiry
    if ! expiry=$(command gcloud config config-helper --format="value(credential.token_expiry.date('%s').float(0,f))" 2> /dev/null) ||
        [[ -n "$expiry" && "$expiry" != <-> ]]; then
        # An explicit account or configuration change can invalidate the cached expiry.
        [[ "${1:-}" == invalidate-on-failure ]] || return 1
        expiry=
    fi
    _GCLOUD_TOKEN_EXPIRY_EPOCH=${expiry:-0}
    [[ -d "$_GCLOUD_TOKEN_CACHE_DIR" ]] || mkdir -p "$_GCLOUD_TOKEN_CACHE_DIR"
    echo "$_GCLOUD_TOKEN_EXPIRY_EPOCH" > "$_GCLOUD_TOKEN_CACHE_FILE.tmp"
    mv "$_GCLOUD_TOKEN_CACHE_FILE.tmp" "$_GCLOUD_TOKEN_CACHE_FILE"
    
    # Update local cache state immediately to prevent reload
    if [[ -f "$_GCLOUD_TOKEN_CACHE_FILE" ]]; then
        _GCLOUD_TOKEN_LAST_LOADED_MTIME=$(zstat +mtime "$_GCLOUD_TOKEN_CACHE_FILE")
    fi
    _gcloud_token_update_prompt_var
}

function refresh_gcloud_token() {
    _gcloud_token_load_cache
    local last_update=0 last_lock=0
    [[ -f "$_GCLOUD_TOKEN_CACHE_FILE" ]] && last_update=$(zstat +mtime "$_GCLOUD_TOKEN_CACHE_FILE")
    [[ -f "$_GCLOUD_TOKEN_LOCK_FILE" ]] && last_lock=$(zstat +mtime "$_GCLOUD_TOKEN_LOCK_FILE")

    if [[ ! -f "$_GCLOUD_TOKEN_CACHE_FILE" ]] || (( EPOCHSECONDS - last_update > 300 )); then
        if (( EPOCHSECONDS - last_lock > 30 )); then
            [[ -d "$_GCLOUD_TOKEN_CACHE_DIR" ]] || mkdir -p "$_GCLOUD_TOKEN_CACHE_DIR"
            touch "$_GCLOUD_TOKEN_LOCK_FILE"
            # On failure, keep the lock for the retry delay above.
            ( _gcloud_token_refresh_sync && rm -f "$_GCLOUD_TOKEN_LOCK_FILE" ) &!
        fi
    fi
}

function gcloud() {
    command gcloud "$@"
    local ret=$?
    local args=" $* "
    if [[ "$args" =~ "[[:space:]]auth[[:space:]]" ]] || \
       [[ "$args" =~ "[[:space:]]config[[:space:]]+set[[:space:]]+account[[:space:]]" ]] || \
       [[ "$args" =~ "[[:space:]]config[[:space:]]+configurations[[:space:]]+activate[[:space:]]" ]]; then
        _gcloud_token_refresh_sync invalidate-on-failure
    fi
    return $ret
}

# --- Initialization (runs when sheldon defers-sources this file) ---
_gcloud_token_load_cache
refresh_gcloud_token
add-zsh-hook precmd refresh_gcloud_token
