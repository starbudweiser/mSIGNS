# mSIGNS

## About

mSIGNS is a native macOS app (Swift, SwiftUI, AppKit) for building and installing HTML email signatures offline, with no online account and no subscription. It imports your existing contact details in read-only mode from Apple Mail, Sent messages, Contacts, vCards or HTML, and exports ready-to-use signatures for Apple Mail, Gmail, Outlook, Thunderbird, Spark, iOS Mail and team CSV batches.

## Fonctionnalités

- 30 modèles de signatures : 10 Classiques, 12 Design d'Auteur (Pellicule, Viseur, À la une, Billet, Clap, Planche contact, Instantané, Grille suisse, Formes, Monogramme, Paraphe, Console) et 8 Métiers (Clé & Plaque, Menu Étoilé, Cockpit GT, Herbier, Acte & Balance, Blueprint, Studio Son, Cabinet Soin).
- Designer Photo & Logo : import PNG, JPG, HEIC, SVG et WebP, 6 formes de cadre, rayon personnalisé, taille, zoom, recadrage X/Y à la souris, centrage automatique sur le visage hors ligne (Apple Vision), 4 contours, 4 filtres et fond transparent.
- Studio Plume, Photologo et Animé : 6 polices calligraphiques libres, signature manuscrite vectorielle, filigrane haute définition, génération IA facultative (clé Gemini dans le Trousseau macOS), aperçu de la première image fixe pour Outlook et export GIF animé de moins de 50 Ko via ImageIO.
- Moteur aléatoire : recompose de nouvelles variantes à partir de vos coordonnées avec 4 verrous (Modèle, Palette, Police, Visuel) et historique des tirages.
- Import local en lecture seule : signatures Apple Mail (`.mailsignature`), mails envoyés (`.emlx`, `.eml`, `.mbox`), Contacts macOS / vCard (`.vcf`), HTML et presse-papiers.
- Export multi-clients et mode sombre : installation directe dans Apple Mail (iCloud et local), bouton d'installation adapté au client mail par défaut, exports Gmail, Outlook (`.htm`, `.rtf`, `.txt`), Thunderbird, Spark, webmails, iOS Mail et lot CSV équipe. Icônes sociales rendues en PNG Retina 2x pour éviter les inversions de couleurs en mode sombre.
- Interface native macOS : modes Sombre commun et Clair sable (Socle Flat Round Design), 4 langues (français, anglais, espagnol, italien), police très lisible (Atkinson Hyperlegible Next), taille du texte jusqu'à 150 % et taille de toute l'interface de 90 à 150 %, mise à jour automatique avec vérification de la signature Developer ID.

## Documentation

- [Présentation (FR / EN)](docs/mSIGNS-presentation-FR-EN.pdf)
- [Guide d'utilisation (FR / EN)](docs/mSIGNS-guide-FR-EN.pdf)

## Compilation locale

```bash
# Version de développement (.dev, données isolées dans ~/Library/Application Support/mSIGNS-dev)
DEV=1 ./build_app.sh

# Compilation standard
./build_app.sh
```

Prérequis : macOS 15+ (Apple Silicon), Xcode Command Line Tools (`swiftc`).

## Licence

MIT. © 2026 Starbudweiser.

## Support / Soutenir

mSIGNS fait partie du DESKTOP MAC TOOLKIT. Si l'application vous est utile, vous pouvez soutenir son développement sur [GitHub Sponsors](https://github.com/sponsors/starbudweiser).
