{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  rustPlatform,
  orjson,
  pydantic,
  regex,
}:

buildPythonPackage rec {
  pname = "torrent-parse-rank";
  version = "0.1.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "g0ldyy";
    repo = "torrent-parse-rank";
    rev = "65c24c70e93509a086481959f4ebce5a68a38196";
    hash = "sha256-f88tLrkyCJ8uQaFirsTRSg2r5nBXJYl3qRNX8XUjpHs=";
  };

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit pname version src;
    hash = "sha256-FvDhSq/8pA5eTdefnI7iyHIsPlhtreA9SBmOPhmOTF4=";
  };

  nativeBuildInputs = [
    rustPlatform.cargoSetupHook
    rustPlatform.maturinBuildHook
  ];

  dependencies = [
    orjson
    pydantic
    regex
  ];

  pythonImportsCheck = [ "torrent_parse_rank_native" ];

  meta = {
    description = "Rust torrent title parser and ranker used by Comet";
    homepage = "https://github.com/g0ldyy/torrent-parse-rank";
    license = lib.licenses.gpl3Plus;
  };
}
