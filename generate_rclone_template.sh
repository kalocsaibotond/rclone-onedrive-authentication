#!/bin/sh

json_get_string() {
  key=$1
  json=$2
  case "$json" in
  *"\"$key\":"*) ;;
  *)
    return 1
    ;;
  esac
  value="${json#*\"$key\":\"}"
  value="${value%%\"*}"
  printf "%s" "$value"
}

json_get_number() {
  key=$1
  json=$2
  case "$json" in
  *"\"$key\":"*) ;;
  *)
    return 1
    ;;
  esac
  value="${json#*\"$key\":}"
  value="${value%%[,\}]*}"
  printf "%s" "$value"
}

authentication_url='https://login.microsoftonline.com/common/oauth2/v2.0/authorize?client_id=d50ca740-c83f-4d1b-b616-12c519384f0c&scope=Files.ReadWrite%20Files.ReadWrite.All%20Sites.Read.All%20Sites.ReadWrite.All%20offline_access&response_type=code&redirect_uri=https://login.microsoftonline.com/common/oauth2/nativeclient'
onedrive_client_id='d50ca740-c83f-4d1b-b616-12c519384f0c' # Client ID of OneDrive for linux client.

echo "Please authenticate yourself at the following link:
$authentication_url
Then paste code or full redirect URL: "
IFS= read -r code
# Extract the code from the redirect URL.
code=${code#*code=}
code=${code%%&*}

# Obtainint tokens.
token_data="$(
  curl -sS -X POST 'https://login.microsoftonline.com/common/oauth2/v2.0/token' \
    --data-urlencode "client_id=$onedrive_client_id" \
    --data-urlencode 'scope=Files.ReadWrite Files.ReadWrite.All Sites.Read.All Sites.ReadWrite.All offline_access' \
    --data-urlencode "code=$code" \
    --data-urlencode 'redirect_uri=https://login.microsoftonline.com/common/oauth2/nativeclient' \
    --data-urlencode 'grant_type=authorization_code'
)"

if ! acces_scope="$(json_get_string 'scope' "$token_data")"; then
  printf 'Error: missing required key "scope"!\n' >&2
  printf 'The redirect URL maybe invalid.\n' >&2
  exit 1
fi
if ! token_type="$(json_get_string 'token_type' "$token_data")"; then
  printf 'Error: missing required key "token_type"!\n' >&2
  printf 'The redirect URL maybe invalid.\n' >&2
  exit 1
fi
if ! access_token="$(json_get_string 'access_token' "$token_data")"; then
  printf 'Error: missing required key "access_token"!\n' >&2
  printf 'The redirect URL maybe invalid.\n' >&2
  exit 1
fi
if ! refresh_token="$(json_get_string 'refresh_token' "$token_data")"; then
  refresh_token=""
fi
if ! expires_in="$(json_get_number 'expires_in' "$token_data")"; then
  printf 'Error: missing required key "expires_in"!\n' >&2
  printf 'The redirect URL maybe invalid.\n' >&2
  exit 1
fi

if [ "null" = "$refresh_token" ] || [ -z "$refresh_token" ]; then
  printf 'Warning: Could not obtain refresh token,\
 so the authentication will expire in %s s!\n' "$expires_in" >&2
  refresh_token=""
fi

# Obtaining drive properties.
drive_properties=$(curl -sS -H "Authorization: Bearer $access_token" \
  'https://graph.microsoft.com/v1.0/me/drive?$select=id,driveType')

if ! drive_id="$(json_get_string 'id' "$drive_properties")"; then
  printf 'Error: missing required key "id"!\n' >&2
  printf 'The access token maybe invalid.\n' >&2
  exit 1
fi
if ! drive_type="$(json_get_string 'driveType' "$drive_properties")"; then
  printf 'Error: missing required key "driveType"!\n' >&2
  printf 'The access token maybe invalid.\n' >&2
  exit 1
fi

# Constructing rclone configuration template
echo "Check the ./rclone_template.conf file and merge it with your own rclone.conf"

old_umask="$(umask)"
umask 0077

cat <<EOF >'rclone_template.conf'
[onedrive-$drive_type]
type = onedrive
client_id = $onedrive_client_id
drive_type = $drive_type
drive_id = $drive_id
access_scopes = $acces_scope
token = {"access_token":"$access_token","token_type":"$token_type","refresh_token":"$refresh_token","expires_in":$expires_in}
EOF

umask "$old_umask"
