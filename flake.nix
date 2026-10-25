{
  description = "Zagitta/gpu-unlock — pre-driver BF16/FP32 issue-rate unlock for NVIDIA Ampere";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Upstream has no flake.nix, so take the plain source tree.  The input is a
    # git reference; update it with `nix flake update gpu-unlock` (no pull
    # script needed).
    gpu-unlock = {
      url = "github:Zagitta/gpu-unlock";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      gpu-unlock,
    }:
    let
      inherit (nixpkgs) lib;

      systems = [ "x86_64-linux" ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      version = lib.removeSuffix "\n" (builtins.readFile "${gpu-unlock}/VERSION");

      mkFirmware = pkgs: pkgs.callPackage ./nix/firmware.nix { src = gpu-unlock; inherit version; };
      mkKernelModule = pkgs: pkgs.linuxPackages.callPackage ./nix/kernel-module.nix {
        src = gpu-unlock;
        inherit version;
      };
    in
    {
      packages = forAllSystems (pkgs: {
        gpu-unlock-firmware = mkFirmware pkgs;
        # Built for nixpkgs' default kernel.  On NixOS use the module below so
        # the module is built for config.boot.kernelPackages instead.
        gpu-unlock = mkKernelModule pkgs;
        default = mkFirmware pkgs;
      });

      nixosModules.default = import ./nix/nixos-module.nix { inherit gpu-unlock version; };
      nixosModules.gpu-unlock = self.nixosModules.default;

      overlays.default = final: _prev: {
        gpu-unlock-firmware = final.callPackage ./nix/firmware.nix {
          src = gpu-unlock;
          inherit version;
        };
      };
    };
}
