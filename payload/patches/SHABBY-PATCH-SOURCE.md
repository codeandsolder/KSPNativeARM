# Shabby `0.4.2-arm` patch source

`Shabby-0.4.2-to-arm-source.patch` is the complete readable upstream source
delta from the official Shabby `0.4.2` tag to source revision
`1b22cd42049bed8f813608a543e84125ffc677b6`.

The installer uses `Shabby-0.4.2-to-0.4.2-arm.bsdiff` so the separate computer
does not need a full .NET SDK and NuGet build restore merely to install one
game dependency. The binary delta accepts only the pinned official 0.4.2 DLL
hash and produces one pinned output hash. `stamp-shabby-arm-version.csx`
documents and verifies the final version-label adjustment: informational and
installer version `0.4.2-arm`, numeric file version `0.4.2.0`.

Upstream source: <https://github.com/KSPModdingLibs/Shabby>
