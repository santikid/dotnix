# Lock screen. With a fingerprint reader (fprintd) it unlocks on touch, in
# parallel with the password field.
{
  theme,
  user,
}: {config, ...}: let
  inherit (theme) colors;
  rgb = color: "rgb(${builtins.substring 1 6 color})";
in {
  programs.hyprlock.enable = true;

  # hyprlock talks to fprintd itself. A fingerprint step in its PAM stack
  # would make every password attempt wait for the reader first.
  security.pam.services.hyprlock.fprintAuth = false;

  home-manager.users.${user.name}.programs.hyprlock = {
    enable = true;
    package = config.programs.hyprlock.package;
    settings = {
      general = {
        hide_cursor = true;
        ignore_empty_input = true;
      };

      auth.fingerprint = {
        enabled = config.services.fprintd.enable;
        ready_message = "Touch ID or password";
        present_message = "Reading fingerprint";
      };

      animations.enabled = false;

      background = [{color = rgb colors.desktop;}];

      label = [
        {
          text = "$TIME";
          color = rgb colors.text;
          font_family = theme.fonts.ui;
          font_size = 72;
          position = "0, 140";
          halign = "center";
          valign = "center";
        }
        {
          text = ''cmd[update:60000] date +"%A, %-d %B"'';
          color = rgb colors.muted;
          font_family = theme.fonts.ui;
          font_size = 16;
          position = "0, 60";
          halign = "center";
          valign = "center";
        }
        {
          text = "$FPRINTPROMPT";
          color = rgb colors.muted;
          font_family = theme.fonts.ui;
          font_size = 11;
          position = "0, -110";
          halign = "center";
          valign = "center";
        }
      ];

      input-field = [
        {
          size = "280, 44";
          position = "0, -50";
          halign = "center";
          valign = "center";
          rounding = 10;
          outline_thickness = 2;
          inner_color = rgb colors.surface;
          outer_color = rgb colors.barBorder;
          check_color = rgb colors.warning;
          fail_color = rgb colors.critical;
          font_color = rgb colors.text;
          font_family = theme.fonts.ui;
          placeholder_text = "Password";
          fail_text = "$FAIL ($ATTEMPTS)";
          fade_on_empty = false;
          dots_size = 0.25;
          dots_spacing = 0.3;
        }
      ];
    };
  };
}
