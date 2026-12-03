{
  lib,
  buildNpmPackage,
  fetchurl,
  makeWrapper,
  nodejs_22,
  ripgrep,
}:

# openclaude from its published npm release (dist/ is prebuilt, so nothing is compiled).
# package-lock.json here was generated from the release's package.json with
# @vscode/ripgrep removed: its postinstall downloads a binary, which a Nix build can't,
# and openclaude falls back to a system `rg` without it (we put nixpkgs' on PATH).
#
# To update: bump `version`, refresh `hash` (nix store prefetch-file <tarball url>),
# regenerate package-lock.json the same way, and set npmDepsHash to lib.fakeHash once
# to read the new value from the build error.
buildNpmPackage rec {
  pname = "openclaude";
  version = "0.32.0";

  src = fetchurl {
    url = "https://registry.npmjs.org/@gitlawb/openclaude/-/openclaude-${version}.tgz";
    hash = "sha256-OInT6ynjPqeXW5VgJOu/NMTAtPGa5so8ef9M0lbguOo=";
  };
  sourceRoot = "package";

  postPatch = ''
    cp ${./package-lock.json} package-lock.json
    # match the lockfile: drop the binary-downloading dependency and dev-only fields
    ${lib.getExe' nodejs_22 "node"} -e '
      const fs = require("fs");
      const p = JSON.parse(fs.readFileSync("package.json"));
      delete p.dependencies["@vscode/ripgrep"];
      delete p.devDependencies; delete p.scripts; delete p.optionalDependencies;
      fs.writeFileSync("package.json", JSON.stringify(p, null, 2));
    '
  '';

  npmDepsHash = "sha256-p7k9sdNeVJp9oy5zf5Xv3sUEVwTO27+NcS1zpgq0wUY=";
  nodejs = nodejs_22;
  dontNpmBuild = true;
  npmFlags = [ "--ignore-scripts" ];

  nativeBuildInputs = [ makeWrapper ];
  postInstall = ''
    wrapProgram $out/bin/openclaude \
      --prefix PATH : ${
        lib.makeBinPath [
          nodejs_22
          ripgrep
        ]
      }
  '';

  meta = {
    description = "Open-source coding-agent CLI (published as @gitlawb/openclaude)";
    homepage = "https://github.com/Twigpine/openclaude";
    mainProgram = "openclaude";
    platforms = lib.platforms.linux;
  };
}
