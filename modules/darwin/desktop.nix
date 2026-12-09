{user, ...}: {
  homebrew.casks = [
    "iina"
    "zen"
  ];

  # Use 1Password's ssh agent. It has to be turned on in the app, under
  # Settings > Developer. The quotes are for the space in the path.
  home-manager.users.${user.name}.programs.ssh.settings."*" = {
    IdentityAgent = "\"~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock\"";
  };
}
