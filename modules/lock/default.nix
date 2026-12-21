# The lock screen: the Quickshell config "rice-lock" (Tokyo rain video), the
# rice-lock command, and swayidle, which locks after 5 min idle and before sleep
# and turns the monitors off after 10 min (rice-dpms, niri or mango).
# PAM service "rice-lock" lives on the NixOS side (modules/desktop.nix).
{ pkgs, lib, ... }:

let
  qtmultimedia = pkgs.kdePackages.qtmultimedia;

  rice-lock = pkgs.writeShellApplication {
    name = "rice-lock";
    runtimeInputs = with pkgs; [ quickshell util-linux coreutils ];
    # Quickshell doesn't ship QtMultimedia; only the lock needs it.
    # The texture switch silences VA-API export failures and saves a little CPU.
    runtimeEnv = {
      QML_IMPORT_PATH = "${qtmultimedia}/lib/qt-6/qml";
      QT_PLUGIN_PATH = "${qtmultimedia}/lib/qt-6/plugins";
      QT_DISABLE_HW_TEXTURES_CONVERSION = "1";
      # Decode on the Intel GPU (VA-API) only: CUDA decoding would wake the
      # NVIDIA dGPU and keep it out of runtime D3 for as long as it's locked.
      QT_FFMPEG_DECODING_HW_DEVICE_TYPES = "vaapi";
    };
    text = builtins.readFile ./rice-lock.sh;
  };
  lock = "${rice-lock}/bin/rice-lock";

  # Monitors off/on in either session (niri or mango).
  rice-dpms = pkgs.writeShellApplication {
    name = "rice-dpms";
    runtimeInputs = [ pkgs.niri pkgs.wlopm ];
    text = builtins.readFile ./rice-dpms.sh;
  };
in
{
  home.packages = [ rice-lock rice-dpms ];

  # The shell's media, phone and weather pieces are copied in, not duplicated.
  xdg.configFile."quickshell/rice-lock".source = pkgs.runCommandLocal "rice-lock-config" { } ''
    cp -r ${lib.cleanSourceWith {
      src = ./.;
      filter = path: type: type == "directory" || lib.hasSuffix ".qml" path
        || lib.hasSuffix ".js" path || lib.hasSuffix ".mp4" path;
    }} $out
    chmod -R u+w $out
    for f in Phone.qml phone.js Weather.qml weather.js media.js; do
      cp ${../shell}/$f $out/$f
    done
  '';

  # -w (the default) waits for rice-lock, which returns once the lock is secure.
  services.swayidle = {
    enable = true;
    timeouts = [
      { timeout = 300; command = lock; }
      {
        timeout = 600;
        command = "${rice-dpms}/bin/rice-dpms off";
        resumeCommand = "${rice-dpms}/bin/rice-dpms on";
      }
    ];
    events = {
      before-sleep = lock;
      lock = lock;
    };
  };
}
