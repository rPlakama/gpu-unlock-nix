{
  lib,
  stdenv,
  fetchurl,
  python3,
  zstd,
  src,
  version,
}:
let
  nvVersion = "610.43.03";

  # Exact inputs pinned by firmware/artifacts-610.43.03.json.  The generator
  # scripts re-check both archives and every extracted/generated file against
  # their own SHA-256, so these hashes and the manifest must agree.
  nvidiaSource = fetchurl {
    name = "NVIDIA-kernel-module-source-${nvVersion}.tar.xz";
    url = "https://download.nvidia.com/XFree86/NVIDIA-kernel-module-source/NVIDIA-kernel-module-source-${nvVersion}.tar.xz";
    hash = "sha256-fhGJI8eiPtw2EU1jJzpG4+BOmvmGlaQiA+esLf6fwdw=";
  };

  nvidiaUtils = fetchurl {
    name = "nvidia-utils-${nvVersion}-1-x86_64_v3.pkg.tar.zst";
    url = "https://archive.cachyos.org/archive/cachyos-v3/nvidia-utils-${nvVersion}-1-x86_64_v3.pkg.tar.zst";
    hash = "sha256-4X58ku7/oXiw/h9A6xekcJX4/Dzkp3vxFc9b1aTfhuk=";
  };
in
stdenv.mkDerivation {
  pname = "gpu-unlock-firmware";
  inherit version src;

  nativeBuildInputs = [
    python3
    zstd
  ];

  unpackPhase = ''
    runHook preUnpack
    cp -r --no-preserve=mode,ownership ${src} source
    cd source
    runHook postUnpack
  '';

  dontConfigure = true;
  # The payload is firmware/binary data, not host executables.
  dontStrip = true;
  dontPatchELF = true;

  buildPhase = ''
    runHook preBuild
    mkdir -p nvidia-source assets
    tar -xf ${nvidiaSource} -C nvidia-source --strip-components=1
    python3 firmware/generate_v67.py ${nvidiaUtils} assets
    python3 firmware/extract_boot_assets.py nvidia-source assets
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    for f in \
      booter_load_ga102.bin \
      gsp_ga10x.bin \
      gsp_boot_ga102.bin \
      gsp_boot_desc_ga102.bin \
      v67-ga102-${nvVersion}.bin
    do
      install -Dm644 "assets/$f" "$out/lib/firmware/gpu-unlock/${nvVersion}/$f"
    done
    install -Dm644 assets/NVIDIA-LICENSE \
      $out/share/licenses/gpu-unlock-firmware/NVIDIA-LICENSE
    install -Dm644 firmware/NOTICE.md \
      $out/share/licenses/gpu-unlock-firmware/NOTICE.md
    runHook postInstall
  '';

  meta = {
    description = "Locally generated pinned NVIDIA ${nvVersion} firmware assets for gpu-unlock";
    homepage = "https://github.com/Zagitta/gpu-unlock";
    license = lib.licenses.unfreeRedistributableFirmware;
    sourceProvenance = [ lib.sourceTypes.binaryFirmware ];
    platforms = lib.platforms.linux;
  };
}
