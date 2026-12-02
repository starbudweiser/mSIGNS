# mSIGNS

## About

**mSIGNS** is a native macOS application (Swift / SwiftUI / AppKit) for crafting corporate, editorial, and animated HTML email signatures. It runs completely offline, imports contact details in read-only mode from Apple Mail, Sent messages, Contacts, vCards, or HTML, and exports Outlook-, Gmail-, and Apple Mail-ready signatures with Retina PNG visuals and lightweight animated GIFs under 50 KB.

## Fonctionnalités

- **22 modèles de signatures** : 10 modèles *Corporate Classics* (minimalisme suisse, direction, finance, duo portrait + marque, commercial, juridique, tech, barre horizontale, conseil, réponse compacte) et 12 modèles *Artistiques & Animés* (calligraphie vivante, éclat logo, bannière dynamique, carte UI, Artlogo, Photologo, sceau, brutaliste sombre, Bauhaus, éditorial magazine, néo-brutaliste, tranche couleur).
- **Designer Photo & Logo** : import PNG/JPG/HEIC/SVG/WebP, 6 formes (cercle, squircle, arrondi, carré, portrait 4:5, hexagone), rayon personnalisé, taille, zoom/cadrage, 4 contours, 4 traitements d'image et fond de logo transparent. Export PNG Retina 2×.
- **Studio Signatures Animées** : tracé calligraphique à l'encre, éclat discret du visuel, bannière dynamique à 2 messages, pulsation CTA, prévisualisation **Image 1 Outlook** et export GIF animé natif `< 50 Ko` via `ImageIO`.
- **Moteur aléatoire** : génère de nouvelles compositions depuis vos coordonnées avec 4 verrous (Modèle, Palette, Police, Visuel) et historique des tirages.
- **Import local multi-sources (lecture seule, hors ligne)** : signatures Apple Mail (`.mailsignature`), mails envoyés (`.emlx`, `.eml`, `.mbox`), Contacts macOS / vCard (`.vcf`), HTML et presse-papiers.
- **Réseaux sociaux & qualité** : LinkedIn, GitHub, Instagram, Flickr, YouTube, X, Portfolio avec alertes de lisibilité Exclaimer en direct (largeur ≤ 600 px, ≤ 4 réseaux, poids < 50 Ko, texte HTML réel).
- **Interface macOS native** : modes Sombre et Clair sable, 4 langues (FR, EN, ES, IT), installation directe dans Apple Mail, copie riche/HTML et export complet en dossier.

## Compilation locale

```bash
# Version de développement (.dev, données isolées dans ~/Library/Application Support/mSIGNS-dev)
DEV=1 ./build_app.sh

# Compilation standard
./build_app.sh
```

Prérequis : macOS 15+ (Apple Silicon), Xcode Command Line Tools (`swiftc`).

## Licence

MIT — © 2026 Starbudweiser.

---

## Support / Soutenir

Si **mSIGNS** vous est utile, vous pouvez soutenir le développement des outils *DESKTOP MAC TOOLKIT* sur [GitHub Sponsors](https://github.com/sponsors/starbudweiser).
