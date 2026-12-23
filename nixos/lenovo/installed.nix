let
  repository = builtins.getFlake (toString ../..);
in
{
  imports = [
    <nixos-installed-config>
    repository.nixosModules.lenovo
  ];
}
