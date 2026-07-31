#!/bin/sh
# Source this file, then run: aws_use

aws_use() {
  aws_use_config_file=${AWS_CONFIG_FILE:-"$HOME/.aws/config"}

  if [ ! -r "$aws_use_config_file" ]; then
    printf 'AWS config file is not readable: %s\n' "$aws_use_config_file" >&2
    return 1
  fi

  aws_use_profiles=$(awk '
    function print_profile() {
      if (profile != "") {
        printf "%s|%s|%s|%s\n", profile, account_id, role_name, region
      }
    }
    /^\[profile [^]]+\]$/ {
      print_profile()
      profile = substr($0, 10, length($0) - 10)
      account_id = ""
      role_name = ""
      region = ""
      next
    }
    /^\[/ {
      print_profile()
      profile = ""
      next
    }
    profile != "" && /^sso_account_id[[:space:]]*=/ {
      sub(/^[^=]*=[[:space:]]*/, "")
      account_id = $0
      next
    }
    profile != "" && /^sso_role_name[[:space:]]*=/ {
      sub(/^[^=]*=[[:space:]]*/, "")
      role_name = $0
      next
    }
    profile != "" && /^region[[:space:]]*=/ {
      sub(/^[^=]*=[[:space:]]*/, "")
      region = $0
    }
    END {
      print_profile()
    }
  ' "$aws_use_config_file")

  if [ -z "$aws_use_profiles" ]; then
    printf 'No named profiles found in: %s\n' "$aws_use_config_file" >&2
    return 1
  fi

  printf '%s\n' 'Select an AWS profile:'
  aws_use_index=0
  printf '%s\n' "$aws_use_profiles" | while IFS='|' read -r aws_use_name aws_use_account aws_use_role aws_use_region; do
    aws_use_index=$((aws_use_index + 1))
    printf '  %s) %s  account=%s  role=%s  region=%s\n' \
      "$aws_use_index" "$aws_use_name" "$aws_use_account" "$aws_use_role" "$aws_use_region"
  done

  printf '%s' 'Choice (or q to cancel): '
  IFS= read -r aws_use_choice
  case "$aws_use_choice" in
    q|Q|'') return 0 ;;
    *[!0-9]*) printf '%s\n' 'Invalid choice.' >&2; return 1 ;;
  esac

  aws_use_selected=$(printf '%s\n' "$aws_use_profiles" | awk -F '|' -v choice="$aws_use_choice" 'NR == choice { print $1 }')
  if [ -z "$aws_use_selected" ]; then
    printf '%s\n' 'Invalid choice.' >&2
    return 1
  fi

  export AWS_PROFILE="$aws_use_selected"
  printf 'Selected AWS_PROFILE=%s\n' "$AWS_PROFILE"

  if aws sts get-caller-identity --profile "$AWS_PROFILE"; then
    return 0
  fi

  printf '%s' 'Sign in with AWS IAM Identity Center now? [y/N]: '
  IFS= read -r aws_use_login
  case "$aws_use_login" in
    y|Y|yes|YES)
      aws sso login --profile "$AWS_PROFILE" && aws sts get-caller-identity --profile "$AWS_PROFILE"
      ;;
    *)
      printf 'AWS_PROFILE is set, but its identity could not be verified.\n' >&2
      return 1
      ;;
  esac
}

alias aws-use=aws_use
