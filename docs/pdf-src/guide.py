"""mSIGNS, document « Guide d'utilisation » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide d'utilisation", "User Guide"), "cover-guide.jpg")
d.cover(("Chaque écran de mSIGNS expliqué pas à pas : modèles, cadrage photo, calligraphie et export multi-clients.",
         "Every screen of mSIGNS explained step by step: templates, photo framing, calligraphy and multi-client export."))
d.toc()

# 1 -------------------------------------------------------------------------------------------------------------------------------
d.opener("1", ("Modèles et aperçu", "Templates and preview"),
         ("Choisir une base parmi 30 modèles et vérifier le rendu avant d'envoyer.",
          "Pick a layout from 30 templates and check how it looks before sending."),
         "templates.jpg", ("Modèles", "Templates"))

d.add(title(("Modèles", "Templates"), ("L'espace de travail", "The workspace")) +
      shot_marked("atelier", [(5, 18), (22, 18), (68, 10), (68, 46), (86, 82), (88, 95)],
            [("Barre d'étapes : Modèles, Infos, Visuel, Plume, Photologo, Animé, Design, Réseaux, Modules et Installer.", "Step rail: Templates, Info, Visual, Pen, Photologo, Animated, Design, Social, Modules and Install."),
             ("Recherche transversale et onglets : 10 Classiques, 12 Design d'Auteur, 8 Métiers et vos signatures sauvées.", "Instant search and tabs: 10 Classics, 12 Signature Design, 8 Trades and your saved signatures."),
             ("Commutateurs d'aperçu : Mail clair / sombre, Bureau / Mobile, Aperçu / Outlook Image 1 / Code HTML.", "Preview toggles: Light / Dark mail, Desktop / Mobile, Preview / Outlook Frame 1 / HTML code."),
             ("Rendu HTML réel dans un faux courriel, sans JavaScript (politique CSP stricte).", "Real HTML rendering inside a sample email, with zero JavaScript (strict CSP)."),
             ("Moteur aléatoire : génère des variantes tout en respectant les quatre verrous activés.", "Random engine: creates variations while keeping any of the four locks intact."),
             ("Bilan qualité Exclaimer (largeur, poids, nombre de réseaux), copie HTML et bouton vert d'installation adapté à votre client mail par défaut.", "Exclaimer health check (width, weight, social count), HTML copy and green install button matched to your default mail app.")]),
      ("Modèles", "Templates"))

# 2 -------------------------------------------------------------------------------------------------------------------------------
d.opener("2", ("Visuel et plume", "Visuals and pen"),
         ("Cadrer un portrait au pixel près et signer à la plume.",
          "Frame a portrait cleanly and sign with a calligraphy stroke."),
         "studio.jpg", ("Studio", "Studio"), right=True)

d.add(title(("Visuel", "Visual"), ("Designer Photo & Logo", "Photo & Logo Designer")) +
      shot("visuel", ("Importez PNG, JPG, HEIC, WebP ou SVG. Choisissez une des 6 formes, glissez la vignette pour recadrer ou cliquez sur « Centrer visage » (Apple Vision hors ligne).",
                      "Import PNG, JPG, HEIC, WebP or SVG. Pick one of 6 frame shapes, drag the thumbnail to reframe or click “Center face” (offline Apple Vision).")) +
      bullets([("Le déplacement horizontal et vertical ne modifie jamais le niveau de zoom.", "Horizontal and vertical shifts never change the zoom level."),
               ("Quatre contours (aucun, fin, accent, double) et quatre filtres (original, noir et blanc, sépia, contraste).", "Four borders (none, thin, accent, double) and four filters (original, monochrome, sepia, contrast).")]),
      ("Studio", "Studio"))

d.add(title(("Plume", "Pen"), ("Plume, Photologo et GIF", "Pen, Photologo and GIF")) +
      shot("plume", ("Six polices calligraphiques libres, signature manuscrite vectorielle, filigrane Photologo HD et export GIF animé de moins de 50 Ko.",
                     "Six open-license calligraphy fonts, vector handwritten signature, HD Photologo watermark and animated GIF export under 50 KB.")) +
      text("L'onglet Animé montre exactement la première image fixe affichée par Outlook classique, afin d'éviter un bloc blanc chez vos correspondants.",
           "The Animated tab shows the exact first static frame that classic Outlook displays, so your recipients never see an empty box."),
      ("Studio", "Studio"))

# 3 -------------------------------------------------------------------------------------------------------------------------------
d.opener("3", ("Installer et exporter", "Install and export"),
         ("Huit clients mail pris en charge, sans bricolage manuel.",
          "Eight mail clients covered, without manual HTML workarounds."),
         "export.jpg", ("Export", "Export"))

d.add(title(("Export", "Export"), ("Installation multi-clients", "Multi-client installation")) +
      shot("export", ("Chaque cible prépare le bon format : .mailsignature enregistré pour Apple Mail, jauge 10 000 caractères pour Gmail, pack .htm/.rtf/.txt pour Outlook.",
                      "Each target outputs the right format: registered .mailsignature for Apple Mail, 10,000-char gauge for Gmail, .htm/.rtf/.txt pack for Outlook.")) +
      bullets([("Le bouton vert en bas à droite détecte automatiquement votre client mail par défaut sur macOS.", "The green button at the bottom right automatically detects your default macOS mail client."),
               ("Les icônes de réseaux sociaux et les éléments graphiques sont rendus en PNG Retina 2x pour rester fidèles en mode sombre.", "Social icons and graphic elements are rendered as 2x Retina PNGs so they stay faithful in Dark Mode.")]),
      ("Export", "Export"))

d.add(title(("Export", "Export"), ("Formats par client mail", "Formats by mail client")) +
      table((["Client mail", "Ce que produit mSIGNS"], ["Mail client", "What mSIGNS produces"]),
            [(["Apple Mail", "Fichier .mailsignature inscrit dans AllSignatures.plist (iCloud et local)"], ["Apple Mail", ".mailsignature file registered in AllSignatures.plist (iCloud and local)"]),
             (["Gmail", "Copie riche avec compteur de caractères (limite 10 000)"], ["Gmail", "Rich copy with live character counter (10,000 limit)"]),
             (["Outlook", "Dossier complet (.htm, .rtf, .txt) compatible moteur Word"], ["Outlook", "Full folder (.htm, .rtf, .txt) compatible with the Word engine"]),
             (["Thunderbird / Spark / Web", "Fichier HTML autonome ou copie riche directe"], ["Thunderbird / Spark / Web", "Standalone HTML file or direct rich copy"]),
             (["Équipe (CSV)", "Génération par lot d'une signature HTML par collaborateur"], ["Team (CSV)", "Batch generation of one HTML signature per team member"])]) +
      note(("Si Apple Mail est ouvert lors de l'installation, mSIGNS vous propose de le quitter puis de le relancer pour que la signature apparaisse aussitôt dans Mail > Réglages > Signatures.",
            "If Apple Mail is open during installation, mSIGNS offers to quit and relaunch it so the signature appears right away in Mail > Settings > Signatures.")),
      ("Export", "Export"))

d.chapter("4", ("Raccourcis et réglages", "Shortcuts and settings"))
d.add(title(("Réglages", "Settings"), ("Confort de lecture", "Reading comfort")) +
      shot("reglages", ("Le bouton à curseurs au bas de la barre d'étapes ouvre les réglages (⌘,).",
                        "The slider button at the bottom of the step rail opens Settings (⌘,).")) +
      bullets([("Police très lisible : Atkinson Hyperlegible Next remplace la police du système. Désactivée par défaut.", "Highly legible font: Atkinson Hyperlegible Next replaces the system font. Off by default."),
               ("Taille du texte : 100, 115, 130 ou 150 %. Seuls les textes de l'appli grandissent.", "Text size: 100, 115, 130 or 150%. Only the app's text grows."),
               ("Taille de l'interface : de 90 à 150 %. Les tailles trop grandes pour l'écran sont grisées.", "Interface size: 90 to 150%. Sizes too large for the screen are greyed out.")]) +
      note(("Ces réglages ne changent pas la signature envoyée.", "These settings do not change the signature you send.")),
      ("Réglages", "Settings"))
d.add(title(("Raccourcis", "Shortcuts"), ("Raccourcis clavier", "Keyboard shortcuts")) +
      table((["Raccourci", "Action"], ["Shortcut", "Action"]),
            [(["⌘I", "Importer depuis Apple Mail, Contacts ou un fichier"], ["⌘I", "Import from Apple Mail, Contacts or a file"]),
             (["⌘S", "Enregistrer la signature dans Mes signatures"], ["⌘S", "Save signature to Saved signatures"]),
             (["⌘R", "Générer une variation aléatoire"], ["⌘R", "Generate a random variation"]),
             (["⌥⌘C / ⇧⌘C", "Copier en texte riche / Copier le code HTML"], ["⌥⌘C / ⇧⌘C", "Copy rich text / Copy HTML code"]),
             (["⌘E", "Exporter le dossier complet (HTML + assets + texte brut)"], ["⌘E", "Export complete bundle (HTML + assets + plain text)"]),
             (["⌘1 / ⌘2", "Basculer entre Sombre commun et Clair sable"], ["⌘1 / ⌘2", "Switch between shared Dark and Sand light"]),
             (["⌥ + / ⌥ − / ⌥ 0", "Agrandir, réduire ou rétablir l'interface"], ["⌥ + / ⌥ − / ⌥ 0", "Zoom the interface in, out or back to actual size"])]) +
      identity("mSIGNS · DESKTOP MAC TOOLKIT", "mSIGNS · DESKTOP MAC TOOLKIT") +
      note(("Les mises à jour automatiques vérifient les releases GitHub une fois par jour et contrôlent la signature Developer ID avant d'installer.",
            "Automatic updates check GitHub releases once a day and verify the Developer ID signature before installing.")),
      ("Raccourcis", "Shortcuts"))
