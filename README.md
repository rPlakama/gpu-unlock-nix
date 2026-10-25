# gpu-unlock flake

Nix packaging for [Zagitta/gpu-unlock](https://github.com/Zagitta/gpu-unlock):
a kernel module that unlocks the FP/BF16 instruction issue rate of NVIDIA
Ampere cards (GA102/GA103/GA104/GA106) before the proprietary `nvidia` driver
binds them.

The upstream source is a **flake input using a git reference**:

```nix
gpu-unlock = {
  url = "github:Zagitta/gpu-unlock";
  flake = false;
};
```

There is no `nix run .#update` / `git pull` script; update the locked upstream
revision with:

```sh
nix flake update gpu-unlock
```

`flake.lock` pins both `nixpkgs` and `gpu-unlock` (currently upstream
`af28cbb`).

## What it provides

| Output | Purpose |
| --- | --- |
| `packages.<system>.gpu-unlock-firmware` (default) | The five pinned NVIDIA 610.43.03 firmware assets, generated locally and installed under `lib/firmware/gpu-unlock/610.43.03/` |
| `packages.<system>.gpu-unlock` | The kernel module built for nixpkgs' default kernel |
| `nixosModules.default` | NixOS integration: firmware, module built for `config.boot.kernelPackages`, initrd load, and the `gpu_unlock.targets=` kernel parameter |
| `overlays.default` | Adds `pkgs.gpu-unlock-firmware` |

Only `x86_64-linux` is supported.

## NixOS usage

Add this flake as an input of your system flake:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    gpu-unlock.url = "path:/home/rplakama/Projects/GPU"; # or github:you/this-flake
  };

  outputs = { self, nixpkgs, gpu-unlock, ... }: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        gpu-unlock.nixosModules.default
        ./configuration.nix
      ];
    };
  };
}
```

and enable it in `configuration.nix`:

```nix
{
  hardware.gpu-unlock = {
    enable = true;

    # "all", or the full PCI addresses as printed by `lspci -D`.
    targets = "all";
    # targets = [ "0000:21:00.0" "0000:22:00.0" ];

    # Re-run the unlock after suspend to RAM (default).
    resume = true;
  };
}
```

Then rebuild and reboot:

```sh
sudo nixos-rebuild switch --flake .#host
```

Verify after boot:

```sh
journalctl -k -b | grep gpu_unlock
lspci -nnk -s 0000:21:00.0
```

### What the NixOS module does

- adds the generated firmware to `hardware.firmware`;
- builds the module against `config.boot.kernelPackages` (so a custom kernel
  works) and adds it to `boot.extraModulePackages`;
- loads `gpu_unlock` from the initrd before `nvidia` can bind a card;
- sets `gpu_unlock.targets=...` (and `gpu_unlock.resume=0` when `resume` is
  disabled) via `boot.kernelParams`.

## Standalone builds

```sh
nix build .#gpu-unlock-firmware   # default
nix build .#gpu-unlock            # module for nixpkgs' default kernel
```

The module package is also importable with a different kernel, e.g.
`linuxPackages.callPackage ./nix/kernel-module.nix { src = ...; version = ...; }`.

## Firmware provenance

The first build downloads about 340 MB:

- `NVIDIA-kernel-module-source-610.43.03.tar.xz` from download.nvidia.com;
- `nvidia-utils-610.43.03-1-x86_64_v3.pkg.tar.zst` from the CachyOS archive.

Both are fixed-output derivations pinned to the SHA-256 values in upstream's
`firmware/artifacts-610.43.03.json`. The upstream generator scripts re-check
the archives and every extracted/generated file, then produce:

```
booter_load_ga102.bin  gsp_ga10x.bin  gsp_boot_ga102.bin
gsp_boot_desc_ga102.bin  v67-ga102-610.43.03.bin
```

The generated firmware is covered by NVIDIA's license (see
`share/licenses/gpu-unlock-firmware/NVIDIA-LICENSE` and `NOTICE.md`); the
kernel module and packaging are GPL-2.0-only.
