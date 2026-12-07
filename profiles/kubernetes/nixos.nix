{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.modules) mkDefault mkIf mkOverride;

  cfg = config.dsqr.nixos.kubeadm;
in
{
  imports = [
    ../observability/nixos.nix
    ../server/nixos.nix
  ];

  dsqr.nixos = {
    kubeadm = {
      enable = true;
      ciliumProxyFirewall.enable = true;
      kubelet.serverTlsBootstrap = true;

      # kubeadm and kubelet come from the pinned nixpkgs-kubernetes input, not
      # from the system nixpkgs. See the note on that input in flake.nix.
      packages.kubernetes = inputs.nixpkgs-kubernetes.legacyPackages.${pkgs.stdenv.hostPlatform.system}.kubernetes;
    };

    # Cilium and Tailscale must share the iptables-nft compatibility layer.
    # NixOS still owns the host firewall through native nftables.
    tailscale.firewallMode = "iptables";

    alloy = {
      role = mkDefault (if cfg.role == null then "kubernetes" else "kubernetes-${cfg.role}");

      kubernetes.cluster = mkIf (cfg.cluster.name != null) (mkOverride 900 cfg.cluster.name);
    };
  };
}
