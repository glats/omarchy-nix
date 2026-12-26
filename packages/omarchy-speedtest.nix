{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

# Upstream ships this as the Arch package `omarchy-speedtest`, installed to
# /usr/lib/omarchy/speedtest, which is where bin/omarchy-network-speedtest looks
# unless OMARCHY_SPEEDTEST_BINARY says otherwise. The recipe mirrors
# omarchy-pkgs/pkgbuilds/omarchy-speedtest (MIT, no dependencies beyond the Go
# standard library).
buildGoModule rec {
  pname = "omarchy-speedtest";
  version = "0.2.4";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omarchy-speedtest";
    tag = "v${version}";
    hash = "sha256-SOqWzqX9PjTtFrWEmVCtsW1nASETL5W9WQ3CUE5HNrs=";
  };

  vendorHash = null;

  # The package is a single main package; its tools/go.mod is for release
  # tooling and is not part of the build.
  subPackages = [ "." ];

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${version}"
  ];

  # Upstream installs the binary to this path so the launcher finds it without
  # extra configuration; keep the same layout and put it on PATH too.
  postInstall = ''
    mkdir -p $out/lib/omarchy
    ln -s $out/bin/omarchy-speedtest $out/lib/omarchy/speedtest
  '';

  meta = {
    description = "Omarchy's network speed test client";
    homepage = "https://github.com/omacom/omarchy-speedtest";
    license = lib.licenses.mit;
    mainProgram = "omarchy-speedtest";
  };
}
