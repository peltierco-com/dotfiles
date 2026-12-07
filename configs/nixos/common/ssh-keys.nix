# SSH public keys for all machines
let
  userKeys = {
    npeltier = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK2/yZ0Bu9O9vtRg0HUetq5yeJIG19mg/sCET3K+soL0 nik.peltier@gmail.com";
  };
in
{
  inherit userKeys;
  sshKeys = builtins.attrValues userKeys;
}