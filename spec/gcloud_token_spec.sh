# spec/gcloud_token_spec.sh

Describe 'gcloud-token.plugin.zsh'
  Include "$SHELLSPEC_PROJECT_ROOT/gcloud-token.plugin.zsh"

  Describe '_gcloud_token_format_duration'
    It 'formats seconds only'
      When call _gcloud_token_format_duration 45
      The output should equal '45s'
    End

    It 'formats minutes and seconds'
      When call _gcloud_token_format_duration 65
      The output should equal '1m5s'
    End

    It 'formats hours, minutes, and seconds'
      When call _gcloud_token_format_duration 3665
      The output should equal '1h1m5s'
    End

    It 'formats days, hours, minutes, and seconds'
      When call _gcloud_token_format_duration 90065
      The output should equal '1d1h1m5s'
    End

    It 'handles zero duration'
      When call _gcloud_token_format_duration 0
      The output should equal '0s'
    End

    It 'handles negative duration'
      When call _gcloud_token_format_duration -10
      The output should equal '0s'
    End
  End

  Describe '_gcloud_token_update_prompt_var'
    # We mock EPOCHSECONDS by overriding it in this scope if possible, 
    # but since it's a readonly special variable in Zsh, we'll just set the expiry relative to it.
    
    It 'sets status to expired when epoch is 0'
      _GCLOUD_TOKEN_EXPIRY_EPOCH=0
      When call _gcloud_token_update_prompt_var
      The variable GCLOUD_TOKEN_INFO should equal "$GCLOUD_TOKEN_EXPIRED_FORMAT"
    End

    It 'sets status to expired when token is past due'
      _GCLOUD_TOKEN_EXPIRY_EPOCH=$((EPOCHSECONDS - 60))
      When call _gcloud_token_update_prompt_var
      The variable GCLOUD_TOKEN_INFO should equal "$GCLOUD_TOKEN_EXPIRED_FORMAT"
    End

    It 'sets status to valid format when token is active'
      _GCLOUD_TOKEN_EXPIRY_EPOCH=$((EPOCHSECONDS + 3600))
      When call _gcloud_token_update_prompt_var
      The variable GCLOUD_TOKEN_INFO should match pattern "*remains: *"
    End
  End

  Describe '_gcloud_token_refresh_sync'
    command() {
      if [[ "$1" == gcloud ]]; then
        print -r -- "$mock_expiry"
        return "$mock_status"
      fi
      builtin command "$@"
    }

    seed_expiry_cache() {
      _GCLOUD_TOKEN_CACHE_DIR="$SHELLSPEC_TMPBASE/refresh-cache"
      _GCLOUD_TOKEN_CACHE_FILE="$_GCLOUD_TOKEN_CACHE_DIR/expiry"
      mkdir -p "$_GCLOUD_TOKEN_CACHE_DIR"
      cached_expiry=$((EPOCHSECONDS + 3600))
      _GCLOUD_TOKEN_EXPIRY_EPOCH=$cached_expiry
      print -r -- "$cached_expiry" > "$_GCLOUD_TOKEN_CACHE_FILE"
      mock_expiry=
      mock_status=0
    }
    BeforeEach 'seed_expiry_cache'

    It 'keeps the cached expiry after a failed background lookup'
      mock_status=17
      When call _gcloud_token_refresh_sync
      The status should be failure
      The variable _GCLOUD_TOKEN_EXPIRY_EPOCH should equal "$cached_expiry"
      The contents of file "$_GCLOUD_TOKEN_CACHE_FILE" should equal "$cached_expiry"
    End

    It 'keeps the cached expiry when a background lookup returns an invalid value'
      mock_expiry=invalid
      When call _gcloud_token_refresh_sync
      The status should be failure
      The contents of file "$_GCLOUD_TOKEN_CACHE_FILE" should equal "$cached_expiry"
    End

    It 'clears the cached expiry after a successful lookup with no token'
      When call _gcloud_token_refresh_sync
      The status should be success
      The contents of file "$_GCLOUD_TOKEN_CACHE_FILE" should equal 0
    End

    It 'stores the new expiry after a successful lookup'
      mock_expiry=$((cached_expiry + 600))
      When call _gcloud_token_refresh_sync
      The status should be success
      The variable _GCLOUD_TOKEN_EXPIRY_EPOCH should equal "$mock_expiry"
      The contents of file "$_GCLOUD_TOKEN_CACHE_FILE" should equal "$mock_expiry"
    End

    It 'clears a previous account expiry when explicit refresh fails'
      mock_status=17
      When call _gcloud_token_refresh_sync invalidate-on-failure
      The status should be success
      The contents of file "$_GCLOUD_TOKEN_CACHE_FILE" should equal 0
      The variable GCLOUD_TOKEN_INFO should equal "$GCLOUD_TOKEN_EXPIRED_FORMAT"
    End
  End

  Describe 'gcloud wrapper'
    # Mocking the internal refresh function to verify it gets called
    _gcloud_token_refresh_sync() {
      echo "refresh_called $*"
    }
    # Mocking the actual gcloud command
    command() {
      if [[ "$1" == "gcloud" ]]; then
        return 0
      fi
    }

    It 'triggers refresh on auth login'
      When call gcloud auth login
      The output should include "refresh_called invalidate-on-failure"
    End

    It 'triggers refresh on config set account'
      When call gcloud config set account test@example.com
      The output should include "refresh_called"
    End

    It 'triggers refresh on config configurations activate'
      When call gcloud config configurations activate my-profile
      The output should include "refresh_called"
    End

    It 'does not trigger refresh on unrelated gcloud commands'
      When call gcloud compute instances list
      The output should not include "refresh_called"
    End
  End
End
