# Aurora Silicon stack: kernel, aura (its m1n1 fork), U-Boot, Mesa, audio and
# firmware handling come from the Aurora module and overlay, built against
# this flake's own nixpkgs.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: {
  # Order matters: Aurora's overlay replaces packages from nixos-apple-silicon's.
  nixpkgs.overlays = [
    inputs.nixos-apple-silicon.overlays.default
    # Aurora's overlay, restricted. It adds its own aurora-* packages, which
    # all pass through, and it also replaces stock nixpkgs packages. Only the
    # replacements listed in `keep` stay global; the rest are parked under
    # `auroraPatched`, so nothing else gets rebuilt against them and patches
    # for desktops this host does not run (GNOME, KDE, Firefox) never apply.
    (final: prev: let
      aurora = inputs.aurora.overlays.default final prev;
      replaced = lib.filterAttrs (name: _: prev ? ${name}) aurora;
      keep = [
        # Boot chain, kernel and graphics.
        "linux-asahi"
        "m1n1"
        "uboot-asahi"
        "mesa"
        # Audio and speaker protection.
        "alsa-ucm-conf-asahi"
        "asahi-audio"
        "bankstown-lv2"
        "lsp-plugins"
        "speakersafetyd"
        # Touch ID.
        "fprintd"
        "libfprint"
      ];
    in
      removeAttrs aurora (lib.subtractLists keep (lib.attrNames replaced))
      // {auroraPatched = replaced;})
    # Aurora compiles Mesa with clang 21, but this nixpkgs' bindgen wraps the
    # clang rustc uses (23). With both on the include path one stdatomic.h
    # shadows the other and the nouveau bindings fail to generate. Give Mesa a
    # bindgen built on the same clang it compiles with.
    (final: prev: {
      mesa = prev.mesa.overrideAttrs (old: {
        nativeBuildInputs =
          map (
            input:
              if lib.getName input == "rust-bindgen"
              then
                final.rust-bindgen.override {
                  rust-bindgen-unwrapped = final.rust-bindgen-unwrapped.override {
                    rustc = final.rustc // {inherit (final) llvmPackages;};
                  };
                }
              else input
          )
          old.nativeBuildInputs;
      });
    })
  ];

  # Aurora's patched daemons, used as services only instead of replacing the
  # packages that half the desktop links against.
  services.upower.package = pkgs.auroraPatched.upower;
  services.udisks2.package = pkgs.auroraPatched.udisks;
  services.power-profiles-daemon.package = pkgs.auroraPatched.power-profiles-daemon;

  # Niri and regreet come from this flake; "minimal" keeps only the hardware
  # services (the default would pull in KDE Plasma and its login manager).
  aurora.desktop = "minimal";

  # Both default to on and cost extra Mesa builds. The FEX layer is built for
  # x86_64 and i686, which the aarch64 CI runner cannot do; the Flatpak GL
  # extension would also enable Flatpak, which this host does not use.
  aurora.fexMesa.enable = false;
  aurora.flatpak.enable = false;

  # Fail the build if the 14-inch M1 Pro's device tree is missing from Stage 2.
  aurora.stage2.requiredBoards = ["j314s"];

  # Aurora's module enables GRUB, the boot loader it is tested with. Its
  # defaults hide the menu; show it so an older generation is easy to pick.
  boot.loader = {
    grub.configurationLimit = 8;
    grub.timeoutStyle = "menu";
    timeout = 5;
  };

  # Touch ID at the lock screen, on top of Aurora's sudo and polkit. swaylock
  # only starts PAM on Enter, so the password is checked first: type it, or
  # press Enter on an empty field and touch the sensor.
  security.pam.services.swaylock = {
    fprintAuth = true;
    rules.auth.fprintd.order = config.security.pam.services.swaylock.rules.auth.unix.order + 1;
  };

  # Aurora's module adds its binary cache as a trusted substituter. Nothing
  # built from this flake's nixpkgs is in it, so keep only the Opal cache.
  nix.settings = {
    extra-substituters = lib.mkForce ["http://opal:8180/dotnix"];
    extra-trusted-public-keys = lib.mkForce [
      "dotnix:N7VDgNbJ+yj6YV97+97s5HrxQ38+27OSPm17BexG3qA="
    ];
  };
}
