{
  lib,
  stdenvNoCC,
  python313,
  makeWrapper,
  mimalloc,
}:

let
  python = python313.override {
    self = python;
    packageOverrides = final: _prev: {
      click-loglevel = final.callPackage ./python/click-loglevel.nix { };
      demagnetize = final.callPackage ./python/demagnetize.nix { };
      mediaflow-proxy = final.callPackage ./python/mediaflow-proxy.nix { };
      torrent-parse-rank = final.callPackage ./python/torrent-parse-rank.nix { };
    };
  };

  pythonEnv = python.withPackages (
    ps: with ps; [
      aiofiles
      aiohttp
      aiosqlite
      asyncpg
      bencode-py
      cryptography
      curl-cffi
      databases
      demagnetize
      fastapi
      gunicorn
      jinja2
      loguru
      mediaflow-proxy
      miniupnpc
      msgpack
      orjson
      prometheus-client
      pydantic-settings
      python-multipart
      torrent-parse-rank
      uvicorn
      websockets
      xxhash
    ]
  );
in
stdenvNoCC.mkDerivation {
  pname = "comet";
  version = "2.58.0-unstable-2026-09-30";

  src = lib.fileset.toSource {
    root = ../.;
    fileset = ../comet;
  };

  nativeBuildInputs = [ makeWrapper ];

  # Comet opens its templates and status videos relative to the working directory; point them at the installed tree so only data/ stays relative and writable.
  postPatch = ''
    substituteInPlace comet/api/endpoints/config.py comet/api/endpoints/admin.py \
      --replace-fail '"comet/templates"' "\"$out/share/comet/comet/templates\""
    substituteInPlace comet/services/status_video.py \
      --replace-fail '"comet/assets/status_videos"' "\"$out/share/comet/comet/assets/status_videos\""
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/comet
    cp -r comet $out/share/comet/
    makeWrapper ${pythonEnv}/bin/python $out/bin/comet \
      --add-flags "-m comet.main" \
      --prefix PYTHONPATH : $out/share/comet \
      --set-default PYTHONMALLOC malloc \
      --set-default LD_PRELOAD ${mimalloc}/lib/libmimalloc.so
    runHook postInstall
  '';

  passthru = { inherit python pythonEnv; };

  meta = {
    description = "Stremio's fastest torrent/debrid search add-on";
    homepage = "https://github.com/g0ldyy/comet";
    license = lib.licenses.gpl3Only;
    mainProgram = "comet";
    platforms = lib.platforms.linux;
  };
}
