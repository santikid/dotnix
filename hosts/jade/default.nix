{user, ...}: {
  imports = [
    ./hardware-configuration.nix
    ./networking.nix
  ];

  sops.age = {
    generateKey = false;
    sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
  };

  boot.loader.grub = {
    enable = true;
    device = "/dev/vda";
    configurationLimit = 5;
  };

  networking = {
    firewall = {
      enable = true;
      allowedTCPPorts = [22 80 443];
    };
  };

  virtualisation.docker.enable = true;
  users.users.${user.name}.extraGroups = ["docker"];

  services = {
    openssh.openFirewall = false;
    qemuGuest.enable = true;
    peerHealthcheck.targets.opal = "http://opal:9100/";
  };

  systemd.tmpfiles.rules = [
    # Git refuses a checkout whose top directory belongs to another user,
    # and srvctl runs Git as the owner of the checkout.
    "d /srv 2775 ${user.name} users -"
  ];

  system.stateVersion = "26.05";
}
