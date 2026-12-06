{ lib, pkgs, ... }:

# Homepage from nixpkgs' module, with its config files kept in the stack.
#
# The module writes the config from Nix options to /etc/homepage-dashboard.
# Here Homepage reads it from its state folder instead, so the files can be
# edited without a new commit: /var/lib/private/homepage-dashboard
# (/var/lib/homepage-dashboard is a link to it, the module runs it with
# DynamicUser). A missing file gets Homepage's default at the next start.

let
  configDir = "/var/lib/homepage-dashboard";
  authDir = "/var/lib/homepage-auth";
  port = 8082;

  # What Homepage gets from the stack's variables, written at each start as
  # root ("+"), since /run/secrets is root's; systemd reads the file before
  # Homepage starts.
  #
  # - The host names it answers to: its route, and the stack's own address
  #   for the health probe.
  # - Each variable named HOMEPAGE_VAR_*, which the config files use as
  #   {{HOMEPAGE_VAR_*}}. API keys stay out of the files that way.
  # - Its sign-in: OIDC when OIDC_ISSUER_URL, OIDC_CLIENT_ID and
  #   OIDC_CLIENT_SECRET are all set, else a password when SIGN_IN_PASSWORD
  #   is set, else none.
  startEnv = pkgs.writeShellScript "homepage-env" ''
    set -eu
    value() { if [ -s "/run/secrets/$1" ]; then cat "/run/secrets/$1"; fi; }
    # A value in double quotes for an EnvironmentFile.
    quote() { printf '"%s"' "$(printf '%s' "$1" | sed 's/[\\"`$]/\\&/g')"; }
    env=/run/homepage-dashboard/start.env
    rm -f "$env"
    umask 077
    domain=$(value HOMELAB_DOMAIN)
    gateway=$(value HOMELAB_GATEWAY)
    issuer=$(value OIDC_ISSUER_URL)
    client=$(value OIDC_CLIENT_ID)
    secret=$(value OIDC_CLIENT_SECRET)
    password=$(value SIGN_IN_PASSWORD)

    # The key that signs sign-in sessions, kept so a restart signs no one out.
    install -d -m 0700 ${authDir}
    if [ ! -s ${authDir}/secret ]; then
      head -c 48 /dev/urandom | base64 -w0 > ${authDir}/secret
    fi

    {
      echo "HOMEPAGE_ALLOWED_HOSTS=$(quote "home.$domain,''${gateway%.*}.2:${toString port}")"
      for f in /run/secrets/HOMEPAGE_VAR_*; do
        [ -f "$f" ] || continue
        echo "$(basename "$f")=$(quote "$(cat "$f")")"
      done
      if { [ -n "$issuer" ] && [ -n "$client" ] && [ -n "$secret" ]; } || [ -n "$password" ]; then
        echo "HOMEPAGE_AUTH_ENABLED=true"
        echo "HOMEPAGE_EXTERNAL_URL=$(quote "https://home.$domain")"
        echo "HOMEPAGE_AUTH_SECRET=$(quote "$(cat ${authDir}/secret)")"
      fi
      if [ -n "$issuer" ] && [ -n "$client" ] && [ -n "$secret" ]; then
        echo "HOMEPAGE_OIDC_ISSUER=$(quote "$issuer")"
        echo "HOMEPAGE_OIDC_CLIENT_ID=$(quote "$client")"
        echo "HOMEPAGE_OIDC_CLIENT_SECRET=$(quote "$secret")"
        echo "HOMEPAGE_OIDC_NAME=OIDC"
      elif [ -n "$password" ]; then
        echo "HOMEPAGE_AUTH_PASSWORD=$(quote "$password")"
      fi
    } > "$env"

    # The first start's services.yaml: a link to the host's dashboard, in
    # place of Homepage's own examples.
    if [ ! -e ${configDir}/services.yaml ]; then
      dashboard=$(value HOMELAB_DASHBOARD_URL)
      cat > ${configDir}/services.yaml <<EOF
    ---
    # Your services, in groups. See https://gethomepage.dev/configs/services/
    # and the stack's README for a widget that shows another stack's data.

    - Host:
        - Dashboard:
            href: $dashboard
            description: homelab-ngx
    EOF
      chmod 0644 ${configDir}/services.yaml
    fi
    # Homepage's defaults for the other files. Homepage would copy them
    # itself, read-only.
    for f in ${pkgs.homepage-dashboard}/share/homepage/src/skeleton/*; do
      [ -e "${configDir}/$(basename "$f")" ] || install -m 0644 "$f" ${configDir}/
    done
  '';
in
{
  services.homepage-dashboard = {
    enable = true;
    listenPort = port;
  };

  systemd.services.homepage-dashboard = {
    environment.HOMEPAGE_CONFIG_DIR = lib.mkForce configDir;
    serviceConfig = {
      RuntimeDirectory = "homepage-dashboard";
      ExecStartPre = [ "+${startEnv}" ];
      EnvironmentFile = lib.mkForce [ "-/run/homepage-dashboard/start.env" ];
      # The resources widget reads the CPU from /proc.
      ProcSubset = lib.mkForce "all";
    };
  };
}
