{
  lib,
  buildPythonPackage,
  fetchPypi,
  hatchling,
  anyio,
  attrs,
  click,
  click-loglevel,
  colorlog,
  httpx,
  torf,
  yarl,
}:

buildPythonPackage rec {
  pname = "demagnetize";
  version = "0.3.0";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-qwI/9y0DzC7TaelKodbVE+V3RzXDre6bxm4nToIHr04=";
  };

  build-system = [ hatchling ];
  dependencies = [
    anyio
    attrs
    click
    click-loglevel
    colorlog
    httpx
    torf
    yarl
  ];

  pythonRelaxDeps = true;

  pythonImportsCheck = [ "demagnetize" ];

  meta = {
    description = "Convert magnet links to .torrent files";
    homepage = "https://github.com/jwodder/demagnetize";
    license = lib.licenses.mit;
  };
}
