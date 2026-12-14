{ pkgs, ... }:

{
  environment.variables = {
    # Prisma engine paths for NixOS (avoids libssl detection failure)
    PRISMA_QUERY_ENGINE_LIBRARY = "${pkgs.prisma-engines_6}/lib/libquery_engine.node";
    PRISMA_QUERY_ENGINE_BINARY = "${pkgs.prisma-engines_6}/bin/query-engine";
    PRISMA_SCHEMA_ENGINE_BINARY = "${pkgs.prisma-engines_6}/bin/schema-engine";
    PRISMA_ENGINES_CHECKSUM_IGNORE_MISSING = "1";
  };

  environment.systemPackages = with pkgs; [
    rustup # The official installer and version manager for the Rust programming language toolchain.
    gcc
    nodejs_22
    pnpm
    prisma-engines_6 # Prisma 7 dropped the query-engine binary these vars point at
    openssl
    pkgs.jonkoi.openclaude # pkgs/openclaude, pinned release
  ];
}
