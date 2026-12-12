{
  pkgs,
  user,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ./storage.nix
  ];

  boot = {
    loader.systemd-boot = {
      enable = true;
      configurationLimit = 5;
    };
    loader.efi.canTouchEfiVariables = true;
    supportedFilesystems = ["btrfs"];
    # e1000e only offers the disable-k1 private flag on Linux >= 7.1.
    kernelPackages = pkgs.linuxPackages_latest;
  };

  # The onboard I219-LM wedges its transmit ring ("Detected Hardware Unit
  # Hang") and takes the host offline. Same workarounds as on obsidian, where
  # TSO/GSO off is what held. TSO/GSO go first so they still apply if the
  # kernel stops offering disable-k1.
  systemd.services.i219-workarounds = let
    nic = "enp0s31f6";
  in {
    description = "Apply Intel I219 stability workarounds";
    wantedBy = ["network-pre.target"];
    before = ["network-pre.target"];
    wants = ["sys-subsystem-net-devices-${nic}.device"];
    after = ["sys-subsystem-net-devices-${nic}.device"];
    path = [pkgs.ethtool];
    script = ''
      ethtool -K ${nic} tso off gso off
      ethtool --set-priv-flags ${nic} disable-k1 on
      ethtool --show-priv-flags ${nic}
      ethtool -k ${nic}
    '';
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
  };

  networking = {
    networkmanager.enable = true;
    firewall = {
      enable = true;

      interfaces.win11br0 = {
        allowedUDPPorts = [53 67];
        allowedTCPPorts = [53];
      };
      extraForwardRules = ''
        iifname "win11br0" ip daddr { 0.0.0.0/8, 10.0.0.0/8, 100.64.0.0/10, 127.0.0.0/8, 169.254.0.0/16, 172.16.0.0/12, 192.168.0.0/16, 198.18.0.0/15, 224.0.0.0/4, 240.0.0.0/4 } drop
        iifname "win11br0" accept
        oifname "win11br0" ct state established,related accept
      '';
    };
  };

  time.timeZone = "Europe/Vienna";

  virtualisation.docker.enable = true;
  virtualisation.incus.enable = true;
  networking.nftables.enable = true;

  services = {
    fwupd.enable = true;
    openssh.openFirewall = false;
    tailscale.useRoutingFeatures = "both";
    udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="power_supply", KERNEL=="BAT0", ATTR{charge_control_end_threshold}="80", ATTR{charge_control_start_threshold}="70"
    '';

    smartd = {
      enable = true;
      autodetect = false;
      devices = [
        {
          device = "/dev/disk/by-id/nvme-eui.5cd2e4289141476a";
          options = "-d nvme";
        }
        {
          device = "/dev/disk/by-id/ata-ST4000VN008-2DR166_ZM40TMXE";
          options = "-d sat -n standby,q";
        }
        {
          device = "/dev/disk/by-id/ata-ST4000VN008-2DR166_ZM40TNB7";
          options = "-d sat -n standby,q";
        }
        {
          device = "/dev/disk/by-id/ata-ST4000VN008-2DR166_ZM40TPHV";
          options = "-d sat -n standby,q";
        }
      ];
    };

    btrfs.autoScrub = {
      enable = true;
      fileSystems = ["/"];
      interval = "monthly";
    };

    peerHealthcheck.targets.opal = "http://opal:9100/";

    logind.settings.Login = {
      HandleLidSwitch = "ignore";
      HandleLidSwitchDocked = "ignore";
      HandleLidSwitchExternalPower = "ignore";
    };

    ntfy-maintenance-alerts = {
      enable = true;
      systemdServices = [
        "btrfs-scrub--"
        "smartd"
      ];
      smartd.enable = true;
    };
  };

  users.users.${user.name}.extraGroups = ["networkmanager" "docker" "incus-admin"];

  environment.systemPackages = with pkgs; [
    btrfs-progs
    e2fsprogs
    ethtool
    fio
    lm_sensors
    pciutils
    restic
    smartmontools
    usbutils
  ];

  system.stateVersion = "26.05";
}
