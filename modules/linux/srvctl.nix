{
  config,
  inputs,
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

  sops.secrets = {
    srvctl_identity = {inherit sopsFile;};
    srvctl_ci_token = {inherit sopsFile;};
    srvctl_known_hosts = {inherit sopsFile;};
    srvctl_url = {inherit sopsFile;};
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
}
