# stack-homepage

[Homepage](https://gethomepage.dev), a start page with links to your
services and widgets that show their status, as a stack for
[homelab-ngx](https://github.com/homelab-ngx/homelab-ngx). It is built from
nixpkgs and keeps its settings in YAML files.

## Getting started

1. Add the stack: `homelab stacks add github:homelab-ngx/stack-homepage`,
   or Add stack on the dashboard's Stacks page.
2. Decide who may open it (see below) and set those variables now.
3. Approve the grants and start the stack.
4. Open `https://home.<your domain>`. The first start writes a
   `services.yaml` with a link to the homelab dashboard, and Homepage's
   own defaults for the other files.

## Who can open it

With none of the sign-in variables set, Homepage asks for no sign-in.
Anyone who can reach `https://home.<your domain>` sees the page and every
widget's data, such as your series list or download queue. The API keys
stay on the server and never reach the browser. Set one of these to close
it:

- `SIGN_IN_PASSWORD`: one password for everyone, on a sign-in page.
- The three OIDC variables (below): sign-in through your OIDC provider.
  They win when both are set.

Restart `homepage-dashboard.service` after a change. The health check
keeps working with either, since `/api/healthcheck` needs no sign-in.

## Sign in through your OIDC provider

Any provider that serves `/.well-known/openid-configuration` works.

1. In your provider, add a client with a client secret and the redirect URL
   `https://home.<your domain>/api/auth/callback/homepage-oidc`.
2. Homepage asks for the scopes `openid email profile`, and shows the
   `name` claim (else `preferred_username`) as the signed-in user.
3. Set `OIDC_ISSUER_URL` to the `issuer` its discovery document names
   (such as `https://auth.example.com`), `OIDC_CLIENT_ID` and
   `OIDC_CLIENT_SECRET` on the stack's Settings page, or with
   `homelab stacks var set homepage <NAME> --value-stdin` (`--secret` for
   the secret).
4. Restart `homepage-dashboard.service` on the stack's page, or with
   `homelab services restart homepage-dashboard.service`. Homepage reads
   the values at start. All three must be set, or it uses the password or
   no sign-in.

Homepage has no user list: every account the provider lets through sees
the same page. Limit who may use the client in your provider.

A provider served by the same host, or on the internet, needs no grant.
One elsewhere on your network needs an egress grant:
`homelab stacks egress add homepage <address> 443/tcp`.

## Edit the page

The files are in `/var/lib/private/homepage-dashboard` in the stack: on the
host, `/var/lib/homelab/appdata/stacks/homepage/root/var/lib/private/homepage-dashboard`.
Edit them as root. Homepage reads them again on the next page load, so a
change needs no restart. A file you delete is written again with
Homepage's default at the next start. The
[Homepage docs](https://gethomepage.dev/configs/) describe each file.

## A widget for another stack

A widget reads the other stack's API from the Homepage stack, so it needs
a way in and, for most apps, the app's API key. As an example, Sonarr in a
stack installed as `downloaders`:

1. Link the two: `homelab stacks link add homepage downloaders`, or Other
   stacks on the stack's Access page. The linked stack then answers at its
   installed name, on the ports its firewall opens, such as
   `http://downloaders:8989`.
2. Store the key as a secret variable whose name starts with
   `HOMEPAGE_VAR_`: Add mapping on the stack's Settings page, with Secret
   ticked, or
   `homelab stacks var set homepage HOMEPAGE_VAR_SONARR_KEY --secret --value-stdin`.
   The stack does not declare these, so pick any name after the prefix.
3. Restart `homepage-dashboard.service`. Homepage reads the keys at start.
4. Add the widget to `services.yaml`, with the key as
   `{{HOMEPAGE_VAR_SONARR_KEY}}`:

   ```yaml
   - Media:
       - Sonarr:
           href: https://sonarr.example.com
           widget:
             type: sonarr
             url: http://downloaders:8989
             key: "{{HOMEPAGE_VAR_SONARR_KEY}}"
   ```

The key then stays out of the YAML files and their backup. Homepage's
[widget docs](https://gethomepage.dev/widgets/) list each app's fields. A
device on your network, rather than a stack, needs an egress grant:
`homelab stacks egress add homepage <address> <port>/tcp`.

## Backup and restore

The backup holds the config folder as it is. The API keys are stack
variables, so they are not in it: the host's own backup of its settings
holds them. The key that signs sign-in sessions is left out too; after a
restore, users sign in again.

To restore, or to move an existing install in:

1. Stop `homepage-dashboard.service` on the stack's page.
2. Restore the folder from your backup, or copy an existing install's
   `config/` folder there.
3. Start the service. Set again any `HOMEPAGE_VAR_` variable the files use
   that the stack does not have.

<!-- manifest:start -->
<!-- Made from homelab-stack.json. Change the manifest, not these lines. -->

Homepage start page and application dashboard with service widgets.

## Services

- [Homepage](https://gethomepage.dev) (`homepage-dashboard.service`): Start page and application dashboard with service API integrations.

## Grants

You approve each of these before the stack starts.

- Route: `home.<your domain>` to port 8082 in the stack.

## Variables

| Name | Kind | Required | Default | Description |
| --- | --- | --- | --- | --- |
| `OIDC_ISSUER_URL` | env | no |  | Your OIDC provider's issuer URL, such as https://auth.example.com. Set it with the two below to sign in through the provider. |
| `OIDC_CLIENT_ID` | env | no |  | The client ID the provider gave Homepage. |
| `OIDC_CLIENT_SECRET` | secret | no |  | The client secret the provider gave Homepage. |
| `SIGN_IN_PASSWORD` | secret | no |  | A password to open the page, when you use no OIDC provider. Unset, with no OIDC either, the page is open to anyone who reaches it. |

## Backup

The stack recommends these folders. None is backed up until you add it to a backup.

- Homepage config: `/var/lib/private/homepage-dashboard` in the stack.

## Health

An update is kept when all of this holds, and rolled back when it does not.

- `homepage-dashboard.service` is active.
- Port 8082 answers at `/api/healthcheck`.

Manifest version 1.1, built with nixpkgs `nixos-unstable`. Runs on [homelab-ngx](https://github.com/homelab-ngx/homelab-ngx).

<!-- manifest:end -->

## License

MIT, see [LICENSE](LICENSE).
