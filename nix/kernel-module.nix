{
  lib,
  stdenv,
  kernel,
  kernelModuleMakeFlags,
  src,
  version,
}:
stdenv.mkDerivation {
  pname = "gpu-unlock";
  inherit version src;

  # The module is built out-of-tree by kernel/gpu_unlock/Makefile.
  hardeningDisable = [ "pic" ];
  dontStrip = true;

  nativeBuildInputs = kernel.moduleBuildDependencies;

  makeFlags = kernelModuleMakeFlags ++ [
    "-C"
    "kernel/gpu_unlock"
    "KDIR=${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
  ];

  installPhase = ''
    runHook preInstall
    # Use the kernel's modules_install so the module is signed (kmodigest,
    # producing the .ko.cer NixOS concatenates into modules.cer) and
    # compressed exactly like the in-tree modules.
    make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
      M=$PWD/kernel/gpu_unlock \
      INSTALL_MOD_PATH=$out \
      INSTALL_MOD_DIR=updates/dkms \
      INSTALL_MOD_STRIP=1 \
      ${lib.escapeShellArgs (kernelModuleMakeFlags ++ [ "DEPMOD=true" ])} \
      modules_install
    runHook postInstall
  '';

  meta = {
    description = "Pre-driver BF16/FP32 issue-rate unlock for NVIDIA Ampere (GA102/GA103/GA104/GA106)";
    homepage = "https://github.com/Zagitta/gpu-unlock";
    license = lib.licenses.gpl2Only;
    platforms = [ "x86_64-linux" ];
  };
}
