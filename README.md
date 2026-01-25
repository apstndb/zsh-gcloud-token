# zsh-gcloud-token

Zsh plugin to track and display gcloud CLI access token expiration in your prompt.

## Features

- Background token expiry tracking using `gcloud config config-helper`.
- Minimal performance impact via background updates and caching.
- Provides `GCLOUD_TOKEN_INFO` variable for your prompt.

## Installation

### Using sheldon

Add the following to your `plugins.toml`:

```toml
[templates]
defer = "{{ hooks?.pre | nl }}{% for file in files %}zsh-defer source \"{{ file }}\"\n{% endfor %}{{ hooks?.post | nl }}"

[plugins.zsh-defer]
github = "romkatv/zsh-defer"

[plugins.zsh-gcloud-token]
github = "apstndb/zsh-gcloud-token"
apply = ["defer"]
```

## Usage

Enable `prompt_subst` and include `$GCLOUD_TOKEN_INFO` in your `PROMPT` or `RPROMPT`:

```zsh
setopt prompt_subst
RPROMPT='[$GCLOUD_TOKEN_INFO]'
```

## Configuration

You can customize the output by setting these variables in your `.zshrc`:

- `GCLOUD_TOKEN_VALID_FORMAT`: Default is `"token_expiry: {{expiry}} remains: {{remains}}"`.
- `GCLOUD_TOKEN_EXPIRED_FORMAT`: Default is `"expired"`.
- `GCLOUD_TOKEN_LOADING_FORMAT`: Default is `"..."`.
- `GCLOUD_TOKEN_DATE_FORMAT`: Default is `"%Y-%m-%dT%H:%M:%S%z"`. Uses `strftime` format.

## Limitations

- This plugin tracks the token of the **currently active configuration**.
- It does not support per-command overrides like `gcloud --account=...` or `gcloud --configuration=...`. The prompt will always reflect the active profile's state.

```