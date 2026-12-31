{
  lib,
  buildGoModule,
  stdenv,
  nodejs_22,
  pnpm_10,
  pnpmConfigHook,
  fetchPnpmDeps,
  go_1_27,
  gitMinimal,
  cacert,
  # Releases are git tags (v2.29.1 as of 2026-12); goreleaser stamps the
  # binary with -X main.version. Without a tag a checkout is a dev build,
  # so the flake passes its revision and this default keeps the upstream
  # zero value.
  version ? "0.0.0",
  commit ? "",
}:

let
  uiSrc = ../ui;

  # Built separately because the Go binary embeds the UI assets
  # (internal/service/frontend/templates.go: //go:embed templates/* assets/*).
  frontend = stdenv.mkDerivation {
    pname = "dagu-ui";
    inherit version;
    src = uiSrc;

    nativeBuildInputs = [
      nodejs_22
      pnpm_10
      pnpmConfigHook
    ];

    pnpmDeps = fetchPnpmDeps {
      pname = "dagu-ui";
      inherit version;
      fetcherVersion = 5;
      src = uiSrc;
      hash = "sha256-Ia917H/TJrrUyMjkA1kbqSLn210QmK6FZNKlZY3e1iE=";
    };

    buildPhase = ''
      runHook preBuild
      NODE_OPTIONS=--max-old-space-size=8192 pnpm build
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      cp -r dist $out
      runHook postInstall
    '';
  };
in

buildGoModule {
  pname = "dagu";
  inherit version;
  src = ../.;

  # go.mod requires go >= 1.27.5; the default toolchain is older. The
  # goModules sub-derivation does not inherit the `go` override, so pin it
  # there too.
  go = go_1_27;
  overrideModAttrs = (
    _: _: {
      nativeBuildInputs = [
        go_1_27
        gitMinimal
        cacert
      ];
    }
  );

  vendorHash = "sha256-5rfr/gWgZBgAF0liEOk/UTE8nB/1k+OltDxPDexdr/4=";

  # The binary entry point is ./cmd; the root package is the embedded
  # engine library.
  subPackages = [ "cmd" ];
  ldflags = [
    "-X main.version=${version}"
    "-X main.commit=${commit}"
  ];
  postInstall = ''
    mv $out/bin/cmd $out/bin/dagu
  '';

  # make cp-assets: webpack output goes where //go:embed picks it up.
  postPatch = ''
    cp -r ${frontend}/* internal/service/frontend/assets/
  '';

  meta = {
    homepage = "https://github.com/dagucloud/dagu";
    description = "Compact, portable workflow engine";
    license = lib.licenses.gpl3Plus;
    mainProgram = "dagu";
  };
}
