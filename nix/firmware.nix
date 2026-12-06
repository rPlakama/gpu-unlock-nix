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

  # The CachyOS package is gone from its archive.  Arch Linux Archive still
  # carries the identical 610.43.03 driver package; only the package file
  # differs (x86_64 vs x86_64_v3), the embedded firmware is byte-identical
  # (gsp_ga10x.bin SHA-256 is re-checked by the generator).
  nvidiaUtils = fetchurl {
    name = "nvidia-utils-${nvVersion}-1-x86_64.pkg.tar.zst";
    url = "https://archive.archlinux.org/packages/n/nvidia-utils/nvidia-utils-${nvVersion}-1-x86_64.pkg.tar.zst";
    hash = "sha256-wzZ/9oYyrH2vbKUO98vdHLXQn3/gsmElsxLHPlKjTPQ=";
  };
in
stdenv.mkDerivation {
  pname = "gpu-unlock-firmware";
  inherit version src;

  postPatch = ''
    substituteInPlace firmware/generate_v67.py \
      --replace-fail \
        'PACKAGE_SHA256 = "e17e7c92eeffa178b0fe1f40eb17a47095f8fc3ce4a77bf115cf5bd5a4df86e9"' \
        'PACKAGE_SHA256 = "c3367ff68632ac7daf6ca50ef7cbdd1cb5d09f7fe0b26125b312c73e52a34cf4"'
  '';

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
