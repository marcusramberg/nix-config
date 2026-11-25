{ lib, pkgs, ... }: {

  services.llama-swap = {
    enable = true;
    listenAddress = "0.0.0.0";
    port = 8081;
    openFirewall = true;
    settings = {
      logLevel = "debug";
      models =
        let
          modelsDir = "/var/lib/llama-models";
          llamaServer = lib.getExe' (pkgs.llama-cpp.override { vulkanSupport = true; }) "llama-server";
          mkCmd = args: lib.concatStringsSep " " (lib.filter (a: a != "") args);
        in
        {
          "qwen-3.6-fable" = {
            cmd = mkCmd [
              "${llamaServer}"
              "--port \${PORT}"
              "-m ${modelsDir}/Qwen3.6-27B-Fable-Fus-711-UnHeretic-NM-DAU-NEO-MAX-NEO-AMD-MTP-IQ4_XS.gguf"
              "--mmproj ${modelsDir}/mmproj-qwen.gguf"
              "-ngl 99"
              "-fa on"
              "-np 1"
              "--spec-type draft-mtp"
              "--spec-draft-n-max 2"
              "-c 70000"
              "--cache-ram 10000"
              "-ctxcp 2"
              "--jinja"
              "--temp 0.6"
              "--top-p 0.95"
              "--top-k 20"
              "--min-p 0.0"
              "--presence-penalty 0.0"
              "--repeat-penalty 1.0"
              "--reasoning on"
              # "--chat-template-kwargs '{" preserve_thinking ": true}'"
            ];
          };
          "Qwen3.8-27B" = {
            cmd = mkCmd [
              "${llamaServer}"
              "--port \${PORT}"
              "-m ${modelsDir}/Qwen3.8-27B-Q4_K_M.gguf"
              "--mmproj ${modelsDir}/mmproj-qwen.gguf"
              "--fit on"
              "-ngl 99"
              "-fa on"
              "-np 1"
              "--spec-type draft-mtp"
              "--spec-draft-n-max 2"
              "-c 70000"
              "--cache-ram 10000"
              "-ctxcp 2"
              "--jinja"
              "--temp 0.6"
              "--top-p 0.95"
              "--top-k 20"
              "--min-p 0.0"
              "--presence-penalty 0.0"
              "--repeat-penalty 1.0"
              "--reasoning off"
              # "--chat-template-kwargs '{" preserve_thinking ": true}'"
            ];
          };
          # Same file ollama's flint:40b points to (RecursiveSI/flint-nvfp4-gguf).
          "flint" = {
            cmd = mkCmd [
              "${llamaServer}"
              "--port \${PORT}"
              "-m ${modelsDir}/flint/flint-nvfp4.gguf"
              "--fit on"
              "-ngl 99"
              "-fa on"
              "-np 1"
              "-c 70000"
              "--cache-ram 10000"
              "-ctxcp 2"
              "--jinja"
              "--temp 1.0"
              "--top-p 0.95"
              "--top-k 20"
              "--min-p 0.0"
            ];
          };
          "borealis2-26b-a4b" = {
            cmd = mkCmd [
              "${llamaServer}"
              "--port \${PORT}"
              "-m ${modelsDir}/borealis2-26b-a4b-preview-Q4_K_M.gguf"
              "--mmproj ${modelsDir}/mmproj_borealis2-26b-a4b-preview-bf16.gguf"
              "--fit on"
              "-ngl 99"
              "-fa on"
              "-np 1"
              "-c 70000"
              "--cache-ram 10000"
              "-ctxcp 2"
              "--jinja"
              "--temp 1.0"
              "--top-p 0.95"
              "--top-k 64"
              "--min-p 0.0"
              "--presence-penalty 0.0"
              "--repeat-penalty 1.0"
              "--reasoning off"
            ];
          };
        };
    };
  };
}
