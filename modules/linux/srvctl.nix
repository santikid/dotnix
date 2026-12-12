{
  config,
  inputs,
  lib,
  pkgs,
  user,
  ...
}: let
  secrets = config.sops.secrets;
  sopsFile = ../../secrets/${config.networking.hostName}.yaml;
  directory = config.services.srvctl.directory;
  # srv-pull runs as the owner of the checkout, so that user reads the deploy key.
  checkoutSecret = {
    inherit sopsFile;
    owner = user.name;
  };

  # srvctl deploys from its own copy of main and never touches the checkout.
  # Stacks that are applied by hand need the checkout pulled first, and the
  # deploy key is the only credential on the host that can fetch it.
  srvPull = pkgs.writeShellApplication {
    name = "srv-pull";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gitMinimal
      pkgs.openssh
      pkgs.yq-go
      config.virtualisation.docker.package
    ];
    text = ''
      root=${lib.escapeShellArg directory}
      url_file=${lib.escapeShellArg secrets.srvctl_url.path}
      identity=${lib.escapeShellArg secrets.srvctl_identity.path}
      known_hosts=${lib.escapeShellArg secrets.srvctl_known_hosts.path}
      cd "$root"

      export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0
      export GIT_CONFIG_COUNT=2
      export GIT_CONFIG_KEY_0=safe.directory GIT_CONFIG_VALUE_0="$root"
      export GIT_CONFIG_KEY_1=core.hooksPath GIT_CONFIG_VALUE_1=/dev/null
      export GIT_SSH_VARIANT=ssh
      export GIT_SSH_COMMAND="ssh -F /dev/null -a -o BatchMode=yes -o IdentitiesOnly=yes -o IdentityAgent=none -o ConnectTimeout=15 -o StrictHostKeyChecking=yes -o UpdateHostKeys=no -o GlobalKnownHostsFile=/dev/null -o UserKnownHostsFile=$known_hosts -i $identity"

      if [[ $(git symbolic-ref --quiet --short HEAD || true) != main ]]; then
        echo "$root is not on main, leaving it alone" >&2
        exit 1
      fi

      url=$(<"$url_file")
      if ! GIT_ALLOW_PROTOCOL=ssh git fetch --quiet --no-tags --no-recurse-submodules -- \
        "$url" refs/heads/main:refs/remotes/origin/main; then
        echo "could not fetch main, or main no longer descends from what was fetched before" >&2
        exit 1
      fi
      before=$(git rev-parse --verify HEAD)
      target=$(git rev-parse --verify 'refs/remotes/origin/main^{commit}')
      if [[ $before == "$target" ]]; then
        echo "$root is already at $(git rev-parse --short HEAD)"
        exit 0
      fi

      # srvctl refuses to start a new project whose Compose file is already
      # installed. Do not install one before srvctl has created its containers.
      inventory=$(git show "$target:srvctl.yml")
      projects=$(yq -r '.projects // {} | to_entries | .[] | [.key, .value.directory] | @tsv' <<<"$inventory")
      while IFS=$'\t' read -r name path; do
        [[ -n $name ]] || continue
        if [[ ! -e $path/compose.yml ]]; then
          containers=$(docker ps --all --quiet --filter "label=com.docker.compose.project=$name")
          if [[ -z $containers ]]; then
            echo "srvctl has not deployed $name yet, and pulling now would block that." >&2
            echo "Run srv-pull again after its next poll." >&2
            exit 1
          fi
        fi
      done <<<"$projects"

      git merge --quiet --ff-only "$target"
      git --no-pager diff --stat "$before" HEAD
      echo "$root is at $(git rev-parse --short HEAD)"
    '';
  };
in {
  imports = [inputs.srvctl.nixosModules.default];

  services.ntfy-maintenance-alerts = {
    enable = true;
    systemdServices = ["srvctl"];
  };

  sops.secrets = {
    srvctl_identity = checkoutSecret;
    srvctl_ci_token = {inherit sopsFile;};
    srvctl_known_hosts = checkoutSecret;
    srvctl_url = checkoutSecret;
  };

  services.srvctl = {
    enable = true;
    mode = "auto";
    directory = "/srv";
    live = true;
    timer.enable = true;
    interval = "5min";
    ssh = {
      urlFile = secrets.srvctl_url.path;
      identityFile = secrets.srvctl_identity.path;
      knownHostsFile = secrets.srvctl_known_hosts.path;
    };
    ciTokenFile = secrets.srvctl_ci_token.path;
  };

  environment.systemPackages = [srvPull];
}
