# Authenticate rclone via OneDrive for Linux Client OAuth

`generate_rclone_template.sh` is a POSIX shell script that authenticates
[rclone](https://github.com/rclone/rclone) using the OAuth client flow of
[OneDrive Client for Linux](https://github.com/abraunegg/onedrive).

## Usage

1. Run `./generate_rclone_template.sh` (requires `curl` and POSIX `sh`).
2. Open the printed Microsoft sign-in URL in your browser, complete authentication,
   and paste the redirect URL (or `code` parameter) back into the prompt.
3. Inspect the generated `./rclone_template.conf` (created with `0600`
   permissions), and merge it with your configuration after successful testing.

## Testing

Run

```sh
rclone --config='rclone_template.conf' lsd 'onedrive-<drive_type>:'
```

where you substitute `<drive_type>` with

- `business` for business accounts,
- `personal` for personal accounts

or the section name inside `[...]` on the first line of the generated
`./rclone_template.conf`.

## Motivation

Many institutional and business Microsoft Entra ID tenants block user consent
for third-party or unverified OAuth apps—including [rclone](https://github.com/rclone/rclone)'s
default client ID and even user-registered single-tenant apps—sending
interactive `rclone config` logins to a "Need admin approval" page for
Microsoft Graph scopes.
While those same organizations often pre-approve [OneDrive Client for Linux](https://github.com/abraunegg/onedrive).
(client ID `d50ca740-c83f-4d1b-b616-12c519384f0c`),
[rclone](https://github.com/rclone/rclone)'s built-in OAuth flow still
fails with that client ID because it uses <http://localhost:53682/> instead of
the registered nativeclient redirect URI and requests its own default set of
OneDrive/SharePoint scopes. This script runs the authorization-code
flow directly against
[https://login.microsoftonline.com/common/oauth2/nativeclient](https://login.microsoftonline.com/common/oauth2/nativeclient)
using the five commonly pre-approved scopes:

- `Files.ReadWrite`,`
- `Files.ReadWrite.All,`
- `Sites.Read.All,`
- `Sites.ReadWrite.All,`
- `offline_access,`

Captures the granted `"scope"` value returned in the token response,
resolves `drive_id` and `driveType` via Microsoft Graph, and generates a
ready-to-merge `rclone.conf` template—avoiding both IT admin-consent delays and
short-lived browser `driveAccessToken` workarounds.
