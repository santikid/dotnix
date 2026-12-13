{
  config,
  inputs,
  user,
  ...
}: let
  secrets = config.sops.secrets;
  sopsFile = ../../secrets/${config.networking.hostName}.yaml;
in {
  imports = [inputs.srvctl.nixosModules.default];

  services.ntfy-maintenance-alerts = {
    enable = true;
    systemdServices = ["srvctl"];
  };

  # systemd loads these as credentials for the service, so nobody else has to
  # read them.
  sops.secrets = {
    srvctl_identity = {inherit sopsFile;};
    srvctl_ci_token = {inherit sopsFile;};
    srvctl_known_hosts = {inherit sopsFile;};
    srvctl_url = {inherit sopsFile;};
  };

  # srvctl owns the /srv checkout: it fast-forwards it to the commit that
  # passed validation and runs Compose in the listed project directories.
  # `sudo systemctl start srvctl.service` polls now.
  services.srvctl = {
    enable = true;
    directory = "/srv";
    user = user.name;
    interval = "5min";
    ssh = {
      urlFile = secrets.srvctl_url.path;
      identityFile = secrets.srvctl_identity.path;
      knownHostsFile = secrets.srvctl_known_hosts.path;
    };
    forge = {
      tokenFile = secrets.srvctl_ci_token.path;
      # The push run of validate.yml in the srv-* repositories.
      context = "srv-validate / validate (push)";
    };
  };
}
