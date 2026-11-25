{ pkgs, ... }:
let
  # Honeykrisp with the compute patches from omacom/mesa#6 (unmerged), at the
  # commit omarchy-mlx benchmarks against. Only llama-swap loads it; the
  # desktop stays on stock Mesa. Measured here against Mesa 26.3.0: flint
  # decode 12.2 -> 15.2 t/s, Qwen3.8-27B prefill 87 -> 94 t/s.
  honeykrisp = pkgs.mesa.overrideAttrs (_: {
    version = "26.3.0-hk-v3";
    src = pkgs.fetchFromGitHub {
      owner = "joshuaswarren";
      repo = "mesa-1";
      rev = "66cb84fd431d5ba7cf733749be0ae91f1e24a725";
      hash = "sha256-wGseMAjmi7+uFS0BozUE9P3bLWDS9ajGo24IXBvnnpY=";
    };
  });
in
{
  # llama-swap passes its environment on to the llama-server processes.
  systemd.services.llama-swap.environment.VK_DRIVER_FILES =
    "${honeykrisp}/share/vulkan/icd.d/asahi_icd.aarch64.json";
}
