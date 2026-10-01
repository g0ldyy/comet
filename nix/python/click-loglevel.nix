{
  lib,
  buildPythonPackage,
  fetchPypi,
  hatchling,
  click,
}:

buildPythonPackage rec {
  pname = "click-loglevel";
  version = "0.7.0";
  pyproject = true;

  src = fetchPypi {
    pname = "click_loglevel";
    inherit version;
    hash = "sha256-oKYj++Ndh/Za4mb4qyfcx+feEBXAsr3KRcV/PvAfYfU=";
  };

  build-system = [ hatchling ];
  dependencies = [ click ];

  pythonImportsCheck = [ "click_loglevel" ];

  meta = {
    description = "Log level parameter type for Click";
    homepage = "https://github.com/jwodder/click-loglevel";
    license = lib.licenses.mit;
  };
}
