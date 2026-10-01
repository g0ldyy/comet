{
  lib,
  buildPythonPackage,
  fetchPypi,
  hatchling,
  aiofiles,
  aiohttp,
  aiohttp-socks,
  beautifulsoup4,
  fastapi,
  gunicorn,
  lxml,
  psutil,
  pycryptodome,
  pydantic-settings,
  tenacity,
  tqdm,
  uvicorn,
  xmltodict,
}:

buildPythonPackage rec {
  pname = "mediaflow-proxy";
  version = "2.4.1";
  pyproject = true;

  src = fetchPypi {
    pname = "mediaflow_proxy";
    inherit version;
    hash = "sha256-tDXMABZgp8MpUuxd1eZinO/l/LmoU0/fCQAL+g//2y0=";
  };

  build-system = [ hatchling ];
  dependencies = [
    aiofiles
    aiohttp
    aiohttp-socks
    beautifulsoup4
    fastapi
    gunicorn
    lxml
    psutil
    pycryptodome
    pydantic-settings
    tenacity
    tqdm
    uvicorn
    xmltodict
  ];

  pythonRelaxDeps = true;

  pythonImportsCheck = [ "mediaflow_proxy" ];

  meta = {
    description = "High-performance proxy server for streaming media";
    homepage = "https://github.com/mhdzumair/mediaflow-proxy";
    license = lib.licenses.mit;
  };
}
