"""mSIGNS, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Créer, tester et installer des signatures mail HTML sur Mac, hors ligne et sans abonnement.",
         "Build, test and install HTML email signatures on Mac, offline and with no subscription."))
d.toc()

# 1 -------------------------------------------------------------------------------------------------------------------------------
d.opener("1", ("Pourquoi mSIGNS", "Why mSIGNS"),
         ("Les générateurs en ligne demandent un compte et envoient vos coordonnées sur un serveur. mSIGNS fait tout sur votre Mac.",
          "Web signature builders ask for an account and store your contact details on a server. mSIGNS keeps everything on your Mac."),
         "why.jpg", ("Présentation", "Overview"))

d.add(title(("Présentation", "Overview"), ("Ce que fait mSIGNS", "What mSIGNS does")) +
      cards([("30 modèles prêts à l'emploi", "Dix mises en page classiques, douze créations graphiques et huit modèles métiers. Chaque option visuelle (forme, police, densité, filet, icônes) s'applique à tous les modèles.",
              "30 ready-to-use templates", "Ten classic layouts, twelve graphic designs and eight trade templates. Every visual setting (frame shape, font, spacing, divider, icons) works across all templates."),
             ("Import local en lecture seule", "mSIGNS lit vos anciennes signatures Apple Mail, vos messages envoyés, vos fiches Contacts, un fichier vCard ou du HTML. Aucun fichier d'origine n'est modifié.",
              "Read-only local import", "mSIGNS reads your existing Apple Mail signatures, Sent messages, macOS Contacts, vCard files or raw HTML. Source files are never touched."),
             ("Fait pour le mode sombre", "Les icônes de réseaux sociaux et les éléments graphiques sont rendus en PNG Retina 2x. Apple Mail n'inverse pas leurs couleurs quand le mode sombre est actif.",
              "Built for Dark Mode", "Social icons and graphic accents are rendered as 2x Retina PNGs. Apple Mail does not invert their colors when Dark Mode is turned on."),
             ("Installation directe", "Le bouton d'installation détecte votre client mail par défaut. Pour Apple Mail, mSIGNS enregistre la signature dans iCloud et en local, prête à être choisie dans les réglages.",
              "Direct installation", "The install button detects your default mail app. For Apple Mail, mSIGNS registers the signature in both iCloud and local folders, ready to pick in settings.")]),
      ("Présentation", "Overview"))

d.add(title(("Atelier", "Workspace"), ("L'écran principal", "The main window")) +
      shot("atelier", ("À gauche, les étapes et les 30 modèles. À droite, l'aperçu en direct (clair, sombre, bureau, mobile, Outlook Image 1 et code HTML).",
                       "On the left, the workflow steps and 30 templates. On the right, the live preview (light, dark, desktop, mobile, Outlook Frame 1 and HTML code).")),
      ("Présentation", "Overview"))

# 2 -------------------------------------------------------------------------------------------------------------------------------
d.opener("2", ("Comment ça marche", "How it works"),
         ("Importer vos coordonnées, ajuster l'image, exporter vers votre messagerie.",
          "Import your details, frame your portrait, export to your mail app."),
         "how.jpg", ("Fonctionnement", "How it works"), right=True)

d.add(title(("Fonctionnement", "How it works"), ("En quatre étapes", "In four steps")) +
      steps([("<b>Collecter vos infos.</b> Saisissez vos coordonnées ou importez-les depuis Apple Mail, vos mails envoyés ou Contacts. Les champs libres (SIRET, mention légale, créneau) s'ajoutent en un clic.",
              "<b>Collect your details.</b> Type your contact info or import it from Apple Mail, Sent mail or Contacts. Extra fields (tax ID, legal notice, booking link) can be added in one click."),
             ("<b>Cadrer le visuel.</b> Importez une photo ou un logo, choisissez la forme du cadre et décalez l'image à la souris. Le centrage automatique repère le visage hors ligne via Apple Vision.",
              "<b>Frame the visual.</b> Import a photo or logo, pick a frame shape and drag to reposition. Auto-centering locates the face offline with Apple Vision."),
             ("<b>Ajouter une touche perso.</b> Choisissez une police calligraphique, un filigrane Photologo ou une animation GIF de moins de 50 Ko, avec aperçu de la première image pour Outlook.",
              "<b>Add a personal touch.</b> Pick a calligraphy font, a Photologo watermark or an animated GIF under 50 KB, with a Frame 1 preview for Outlook."),
             ("<b>Installer ou exporter.</b> Un clic installe la signature dans Apple Mail ou exporte un paquet prêt pour Gmail, Outlook, Thunderbird, Spark, iOS Mail ou un déploiement d'équipe en CSV.",
              "<b>Install or export.</b> One click installs the signature in Apple Mail or exports a ready package for Gmail, Outlook, Thunderbird, Spark, iOS Mail or a team CSV batch.")]) +
      note(("Le moteur aléatoire recompose de nouvelles variantes à partir de vos coordonnées. Quatre verrous (Modèle, Palette, Police, Visuel) figent ce que vous voulez garder.",
            "The random engine builds new variations from your details. Four locks (Template, Palette, Font, Visual) keep whatever you want fixed.")),
      ("Fonctionnement", "How it works"))

# 3 -------------------------------------------------------------------------------------------------------------------------------
d.opener("3", ("En bref", "At a glance"),
         ("La fiche technique et les choix assumés de mSIGNS.",
          "Technical specs and the deliberate boundaries of mSIGNS."),
         "brief.jpg", ("En bref", "At a glance"))

d.add(title(("En bref", "At a glance"), ("Fiche technique", "Technical specs")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Version", "1.1.0 · licence MIT"], ["Version", "1.1.0 · MIT license"]),
             (["Système", "macOS 15 ou plus · Apple Silicon"], ["System", "macOS 15 or later · Apple Silicon"]),
             (["Langues", "français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Réseau", "100 % hors ligne (hors vérification de mise à jour et génération IA optionnelle)"], ["Network", "100% offline (aside from update checks and optional AI generation)"]),
             (["Apparence", "sombre commun ou clair sable (Flat Round Design)"], ["Appearance", "shared dark or sand light (Flat Round Design)"]),
             (["Lecture", "police très lisible, texte jusqu'à 150 %, interface de 90 à 150 %"], ["Reading", "highly legible font, text up to 150%, interface 90 to 150%"])]) +
      h3(("Ce que mSIGNS ne fait pas", "What mSIGNS does not do")) +
      bullets([("Il n'héberge aucune image en ligne : les visuels sont embarqués ou exportés dans un dossier local.", "It does not host images online: visuals are embedded or exported to a local folder."),
               ("Il ne lit jamais le contenu de vos mails sans votre action explicite.", "It never reads your mail folders unless you ask it to import."),
               ("La génération de signature par IA (Gemini) est facultative et demande votre propre clé API, rangée dans le Trousseau macOS.", "AI signature generation (Gemini) is optional and uses your own API key, stored in the macOS Keychain."),
               ("Aucun suivi, aucune télémétrie, aucun compte utilisateur.", "No tracking, no telemetry, no user account.")]),
      ("En bref", "At a glance"))

d.chapter("4", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("mSIGNS fait partie du DESKTOP MAC TOOLKIT.", "mSIGNS is part of the DESKTOP MAC TOOLKIT.") +
      text(["mSIGNS est publié sous <b>licence MIT</b>, en l'état et sans garantie. Le code source est disponible sur <b>github.com/starbudweiser/mSIGNS</b>."],
           ["mSIGNS is released under the <b>MIT license</b>, as is and without warranty. Source code is at <b>github.com/starbudweiser/mSIGNS</b>."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : entièrement facultatif, aucune fonction bloquée. Lien dans la fenêtre « À propos » : github.com/sponsors/starbudweiser.",
            "<b>♥ Support the project</b>: optional, no feature locked. Link in the “About” window: github.com/sponsors/starbudweiser.")) +
      stats([("30", ("modèles inclus", "included templates")), ("8", ("clients mail gérés", "supported mail clients")), ("4", ("langues", "languages")), ("1.1.0", ("version décrite ici", "version described here"))]),
      ("Licence", "License"))
