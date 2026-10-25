{ gpu-unlock, version }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.hardware.gpu-unlock;

  firmware = pkgs.callPackage ./firmware.nix {
    src = gpu-unlock;
    inherit version;
  };

  kernelModule = config.boot.kernelPackages.callPackage ./kernel-module.nix {
    src = gpu-unlock;
    inherit version;
  };

  targets =
    if builtins.isList cfg.targets then lib.concatStringsSep "," cfg.targets else cfg.targets;
in
{
  options.hardware.gpu-unlock = {
    enable = lib.mkEnableOption "the gpu-unlock pre-driver Ampere BF16/FP32 unlock";

    targets = lib.mkOption {
      type = lib.types.either (lib.types.enum [ "all" ]) (lib.types.nonEmptyListOf lib.types.str);
      default = "all";
      example = [
        "0000:21:00.0"
        "0000:22:00.0"
      ];
      description = ''
        Cards to unlock, passed as `gpu_unlock.targets=`: `"all"`, or a list of
        full PCI addresses as printed by {command}`lspci -D`.
      '';
    };

    resume = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Unlock the cards again after resume from suspend to RAM, which powers
        them off and resets the speed selectors.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # The module loads gpu-unlock/610.43.03/* from /lib/firmware.
    hardware.firmware = [ firmware ];

    boot.extraModulePackages = [ kernelModule ];

    # gpu_unlock has to run before nvidia binds the cards.  NixOS keeps these
    # lists sorted, and "gpu_unlock" sorts before "nvidia".
    boot.initrd.kernelModules = [ "gpu_unlock" ];
    boot.kernelModules = [ "gpu_unlock" ];

    boot.kernelParams =
      [ "gpu_unlock.targets=${targets}" ]
      ++ lib.optional (!cfg.resume) "gpu_unlock.resume=0";
  };
}
