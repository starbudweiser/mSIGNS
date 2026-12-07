# mSIGNS — Instructions projet

- **Suite** : DESKTOP MAC TOOLKIT (`fr.stephan.msigns`, version dev `fr.stephan.msigns.dev`).
- **Design** : **Flat Round Design** du Socle (`/Volumes/SKYRIM/TOOLS/DESIGN/Socle/`), modes **Sombre commun** (`#131316`) et **Clair sable** (`#ece3d0`).
- **Maquette de référence** : `maquettes/maquettes.html`.
- **Langues** : français, anglais, espagnol et italien dans `Sources/L10n.swift` (parité stricte des clés).
- **Compilation locale** :
  - Dev : `DEV=1 NO_OPEN=1 ./build_app.sh`
  - Installation locale : `/Volumes/OWC 6To/TAF/DEV/_TOOLS/build_all.sh mSIGNS`
  - Tests : `swiftc -O -swift-version 5 -parse-as-library -target arm64-apple-macos15 Sources/Models.swift Sources/L10n.swift Sources/ImageProcessor.swift Sources/SignatureRenderer.swift Sources/SourceImporter.swift Sources/MailInstaller.swift Sources/CalligraphyEngine.swift tests/run_tests.swift -o /tmp/msigns_tests && /tmp/msigns_tests`
- **Sécurité** : zéro JavaScript dans `WKWebView`, CSP `default-src 'none'`, échappement HTML complet, validation stricte des URLs et des chemins locaux, import multi-sources en lecture seule et hors ligne.
