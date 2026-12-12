{
  config,
  lib,
  pkgs,
  ...
}:

{
  config = lib.mkIf config.jonkoi.virtualization.kubernetes.enable {
    environment.systemPackages = with pkgs; [
      kubectl # the full `kubernetes` package pulled in the whole server side
      kubernetes-helm
      kubectx # kubectx + kubens: switch contexts / namespaces
      minikube
    ];
  };
}
