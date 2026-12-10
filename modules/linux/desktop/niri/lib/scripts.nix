{
  browserPackage,
  config,
  lib,
  pkgs,
  theme,
}: let
  inherit (theme) cursor;

  # hyprlock stays in the foreground until the session is unlocked, so start
  # it in the background (once) and give it a moment to cover the screen
  # before swayidle lets the machine go to sleep.
  lock = pkgs.writeShellApplication {
    name = "lock-screen";
    runtimeInputs = [config.programs.hyprlock.package pkgs.coreutils pkgs.procps];
    text = ''
      pidof hyprlock >/dev/null && exit 0
      hyprlock --immediate-render --no-fade-in >/dev/null 2>&1 &
      sleep 0.5
    '';
  };
  lockCommand = lib.getExe lock;

  screenshot = pkgs.writeShellApplication {
    name = "screenshot";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.grim
      pkgs.libnotify
      pkgs.slurp
      pkgs.wl-clipboard
    ];
    text = ''
      mode="''${1:-area}"
      dir="''${XDG_SCREENSHOTS_DIR:-$HOME/Pictures/Screenshots}"
      mkdir -p "$dir"

      timestamp="$(date '+%Y-%m-%d %H-%M-%S')"
      file="$dir/Screenshot from $timestamp.png"

      case "$mode" in
        full)
          grim - | tee "$file" | wl-copy --type image/png
          ;;
        area)
          geometry="$(slurp)" || exit 0
          [[ -n "$geometry" ]] || exit 0
          grim -g "$geometry" - | tee "$file" | wl-copy --type image/png
          ;;
        *)
          echo "usage: screenshot [full|area]" >&2
          exit 64
          ;;
      esac

      notify-send --app-name=screenshot "Screenshot copied" "$(basename "$file")"
    '';
  };

  commands = {
    browser = lib.getExe browserPackage;
    files = lib.getExe pkgs.nautilus;
    niri = lib.getExe config.programs.niri.package;
    noctalia = lib.getExe config.programs.noctalia.package;
    screenshot = lib.getExe screenshot;
    swayidle = lib.getExe pkgs.swayidle;
    tailscale = lib.getExe pkgs.tailscale;
    terminal = lib.getExe' pkgs.foot "foot";
    xwaylandSatellite = lib.getExe pkgs.xwayland-satellite;
  };
in {
  inherit
    commands
    cursor
    lockCommand
    ;
}
