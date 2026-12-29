# T3 Code (t3.codes): the headless server as a systemd user service, reached
# from other machines over Tailscale on port 3773. State stays in ~/.t3.
{
  inputs,
  pkgs,
  user,
  ...
}: let
  # Same source as the agents in coding-agents.nix; nixpkgs is too slow.
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in {
  # Start the server at boot and keep it running across logouts.
  users.users.${user.name}.linger = true;

  home-manager.users.${user.name} = {
    programs.t3code = {
      enable = true;
      package = llmAgents.t3code.override {
        providerPackages = [llmAgents.codex llmAgents.claude-code];
      };
      server = {
        enable = true;
        extraArgs = ["--host" "0.0.0.0"];
      };
    };

    # A restart ends running agent turns, so a switch leaves the server alone.
    # Move to the new version with `systemctl --user restart t3code`.
    systemd.user.services.t3code.Unit.X-SwitchMethod = "keep-old";
  };
}
