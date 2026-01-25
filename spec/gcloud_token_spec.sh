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

  Describe 'gcloud wrapper'
    # Mocking the internal refresh function to verify it gets called
    _gcloud_token_refresh_sync() {
      echo "refresh_called"
    }
    # Mocking the actual gcloud command
    command() {
      if [[ "$1" == "gcloud" ]]; then
        return 0
      fi
    }

    It 'triggers refresh on auth login'
      When call gcloud auth login
      The output should include "refresh_called"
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
