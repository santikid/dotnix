# Rex (superlogical.com/rex): a personal Rex server for the user, reached from
# other machines over ssh (`rex hosts add LABEL ssh://USER@HOST`). It listens
# only on its Unix socket, so nothing new is exposed on the network.
{
  inputs,
  user,
  ...
}: {
  # Keep the user's server, and every session in it, running across logouts.
  # Without this, systemd stops it when the last login session ends.
  users.users.${user.name}.linger = true;

  home-manager.users.${user.name} = {
    imports = [inputs.rex.homeManagerModules.default];

    # The rex command, its terminfo entry and the ssh guard: ssh from a Rex
    # terminal announces xterm-256color instead of xterm-rex, which other
    # hosts have no terminfo entry for. The guard is added through
    # programs.ssh, which modules/home.nix enables.
    programs.rex.enable = true;

    # The personal server, as a systemd user service.
    services.rex.enable = true;
  };
}
