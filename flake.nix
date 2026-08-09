{
  description = "Portable Niri and Noctalia v5 bootstrap modules";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    noctalia.url = "github:noctalia-dev/noctalia";
  };

  outputs = { self, noctalia, ... }: {
    nixosModules.default = { ... }: {
      imports = [ ./nix/module.nix ];
      _module.args.inputs = { inherit noctalia; };
    };
    homeManagerModules.default = { ... }: {
      imports = [ ./nix/home-manager.nix ];
      _module.args.inputs = { inherit noctalia; };
    };
  };
}
