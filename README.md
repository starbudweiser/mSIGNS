# mSIGNS

## About

**mSIGNS** is a native macOS application (Swift / SwiftUI / AppKit) for crafting corporate, editorial, and animated HTML email signatures. It runs completely offline, imports contact details in read-only mode from Apple Mail, Sent messages, Contacts, vCards, or HTML, and exports Outlook-, Gmail-, and Apple Mail-ready signatures with Retina PNG visuals and lightweight animated GIFs under 50 KB.

## Fonctionnalités

- **30 modèles de signatures** : 10 Classiques (minimaliste suisse, direction, finance, duo portrait + marque, commercial, juridique, tech, barre horizontale, conseil, réponse compacte), 12 Design d'Auteur (Pellicule, Viseur, À la une, Billet, Clap, Planche contact, Instantané, Grille suisse, Formes, Monogramme, Paraphe, Console) et 8 Métiers (Clé & Plaque, Menu Étoilé, Cockpit GT, Herbier, Acte & Balance, Blueprint, Studio Son, Cabinet Soin).
- **Designer Photo & Logo** : import PNG/JPG/HEIC/SVG/WebP, 6 formes (cercle, squircle, arrondi, carré, portrait 4:5, hexagone), rayon personnalisé, taille, zoom, recadrage X/Y manuel, auto-centrage sur le visage hors ligne via Apple Vision, 4 contours, 4 filtres et fond transparent.
- **Studio Plume, Photologo & Animé** : 6 polices calligraphiques OFL, signature manuscrite vectorielle ou filigrane haute définition, génération IA optionnelle (clé Gemini stockée dans le Trousseau macOS), aperçu **Image 1 Outlook** et export GIF animé `< 50 Ko` via `ImageIO`.
- **Moteur aléatoire** : recompose de nouvelles variantes à partir de vos coordonnées avec 4 verrous (Modèle, Palette, Police, Visuel) et historique des tirages.
- **Import local multi-sources (lecture seule, hors ligne)** : signatures Apple Mail (`.mailsignature`), mails envoyés (`.emlx`, `.eml`, `.mbox`), Contacts macOS / vCard (`.vcf`), HTML et presse-papiers.
- **Export multi-clients & conformité** : installation directe dans Apple Mail (iCloud et local) et bouton d'installation adapté au client mail par défaut, exports Gmail, Outlook (`.htm`, `.rtf`, `.txt`), Thunderbird, Spark, webmails, iOS Mail et lot CSV équipe. Icônes sociales rendues en PNG Retina 2× pour préserver les couleurs en mode sombre.
- **Interface macOS native** : modes Sombre commun et Clair sable (Socle Flat Round Design), 4 langues (français, anglais, espagnol, italien), mise à jour automatique signée Developer ID.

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
