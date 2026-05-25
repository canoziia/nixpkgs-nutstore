{
  lib,
  stdenv,
  callPackage,
  ...
}@args:
let
  pname = "nutstore";

  version = "6.4.3";
  hash_x86_64-linux = "sha256-sG3NrWTP1joKztkNddzz8x1xPVg9qZIKlKI7tIw/2xI=";
  hash_aarch64-linux = "sha256-2VoEq8OaY+fRUAwQ0oj6/E6p+YbCPMh8jyJL+4QWHfY=";

  meta = {
    description = "Nutstore (坚果云) - A cross-platform cloud storage client for file sync, sharing and backup";
    homepage = "https://www.jianguoyun.com/";
    license = lib.licenses.unfree;
    mainProgram = "nutstore";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
in
let
  config =
    if stdenv.hostPlatform.isAarch64 then
      {
        hash = hash_aarch64-linux;
        arch = "aarch64";
      }
    else
      {
        hash = hash_x86_64-linux;
        arch = "x86_64";
      };
in
callPackage ./linux.nix {
  inherit pname meta version;
  passthru.updateScript = ./update.sh;
  url =
    args.url
      or "https://pkg-cdn.jianguoyun.com/static/exe/installer/nutstore_linux_dist_${config.arch}.tar.gz";
  hash = args.hash or config.hash;
}
